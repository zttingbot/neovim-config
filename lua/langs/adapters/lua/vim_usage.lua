---Tells whether Lua code needs Neovim, because it uses the global `vim`.
---
---A script may have its own variable with that name, so this follows Lua's
---scopes to what each `vim` refers to, and each `_G` that it is read from.

local M = {}

---Tables that code reads a field of, any of which may be `vim`. A text search
---would also find it in strings and comments, and in fields of other tables with
---that name.
local FIELD_READS = vim.treesitter.query.parse(
  "lua",
  [[
    (dot_index_expression table: (_) @table)
    (bracket_index_expression table: (_) @table)
  ]]
)

---Where code assigns to `vim` or `_G`, which includes the values of
---`local vim = ...`.
local ASSIGNMENTS = vim.treesitter.query.parse(
  "lua",
  [[
    (assignment_statement (variable_list name: (identifier) @name (#any-of? @name "vim" "_G")))
  ]]
)

---Position of a name among those a node declares.
---@param node TSNode? list of variables or parameters, or a loop's clause
---@param name string
---@param code string
---@return integer?
local function position_of(node, name, code)
  for i, declared in ipairs(node and node:field("name") or {}) do
    if vim.treesitter.get_node_text(declared, code) == name then
      return i
    end
  end
end

---@param node TSNode
---@param type string
---@return TSNode?
local function child_of_type(node, type)
  return vim.iter(node:iter_children()):find(function(child)
    return child:type() == type
  end)
end

---What an assignment sets a variable to, if anything.
---@param assignment TSNode
---@param name string
---@param code string
---@return TSNode?
local function value_of(assignment, name, code)
  local position = position_of(child_of_type(assignment, "variable_list"), name, code)
  local values = child_of_type(assignment, "expression_list")
  return position and values and values:field("value")[position]
end

---Whether a statement declares a local with this name.
---@param statement TSNode
---@param name string
---@param code string
---@return boolean
local function declares(statement, name, code)
  if statement:type() == "function_declaration" then
    return child_of_type(statement, "local") ~= nil and position_of(statement, name, code) ~= nil
  elseif statement:type() ~= "variable_declaration" then
    return false
  end
  -- `local vim` alone has no assignment.
  local assignment = child_of_type(statement, "assignment_statement")
  return position_of(child_of_type(assignment or statement, "variable_list"), name, code) ~= nil
end

---Last statement in a block that declares a local with this name.
---@param block TSNode
---@param before TSNode? only look at the statements before this one
---@param name string
---@param code string
---@return TSNode?
local function find_in_block(block, before, name, code)
  local found
  for statement in block:iter_children() do
    if before and statement:equal(before) then
      break
    end
    if declares(statement, name, code) then
      found = statement
    end
  end
  return found
end

---Find the local variable that an identifier refers to.
---@param node TSNode
---@param code string
---@return TSNode? declaration statement, parameters or loop clause that declares it
local function find_local(node, code)
  local name = vim.treesitter.get_node_text(node, code)
  local child, parent = node, node:parent()
  while parent do
    local type = parent:type()
    local body = parent:field("body")[1]
    local in_body = body ~= nil and body:equal(child)
    local found
    if type == "block" or type == "chunk" then
      found = find_in_block(parent, child, name, code)
    elseif type == "repeat_statement" and body and not in_body then
      -- The condition after `until` sees the variables of the body.
      found = find_in_block(body, nil, name, code)
    elseif type == "for_statement" and in_body then
      local clause = parent:field("clause")[1]
      -- `for i = 1, 2` has the name itself, `for a, b in` a list of them.
      if position_of(clause, name, code) or position_of(child_of_type(clause, "variable_list"), name, code) then
        found = clause
      end
    elseif (type == "function_declaration" or type == "function_definition") and in_body then
      local parameters = parent:field("parameters")[1]
      if position_of(parameters, name, code) then
        found = parameters
      elseif declares(parent, name, code) then
        -- A local function can call itself.
        found = parent
      end
    end
    if found then
      return found
    end
    child, parent = parent, parent:parent()
  end
end

local is_global

---Whether an identifier refers, or may refer, to the global with its name, also
---through a local such as `local vim = vim`. An assignment counts wherever it
---is, because the order in which code runs isn't known.
---@param node TSNode `vim` or `_G`
---@param code string
---@param checked table<string, true> locals already looked at, by name and node id
---@return boolean
local function refers_to_global(node, code, checked)
  local declaration = find_local(node, code)
  if not declaration then
    return true
  end
  local name = vim.treesitter.get_node_text(node, code)
  -- One statement can declare both names.
  local key = name .. declaration:id()
  -- The search ends at the first global value, so a local seen before has none,
  -- or is being checked now, as in `vim = vim or {}`.
  if checked[key] then
    return false
  end
  checked[key] = true
  for _, assigned in ASSIGNMENTS:iter_captures(node:tree():root(), code) do
    if vim.treesitter.get_node_text(assigned, code) == name then
      local assignment = assert(assert(assigned:parent()):parent())
      local statement = assert(assignment:parent())
      local target = statement:type() == "variable_declaration" and statement or find_local(assigned, code)
      if target and target:equal(declaration) then
        local value = value_of(assignment, name, code)
        if value and is_global(value, name, code, checked) then
          return true
        end
      end
    end
  end
  return false
end

---Whether an expression reads a global from `_G`, however it is written.
---@param node TSNode
---@param name string
---@param code string
---@param checked table<string, true>
---@return boolean
local function is_global_field(node, name, code, checked)
  local field = node:field("field")[1]
  if node:type() == "bracket_index_expression" then
    -- The name without its quotes. `_G[vim]` has no string to take it from.
    field = field and field:field("content")[1]
  elseif node:type() ~= "dot_index_expression" then
    return false
  end
  return field ~= nil
    and vim.treesitter.get_node_text(field, code) == name
    and is_global(node:field("table")[1], "_G", code, checked)
end

---Whether a value is, or may be, the global with this name.
---@param value TSNode
---@param name string
---@param code string
---@param checked table<string, true>
---@return boolean
function is_global(value, name, code, checked)
  if value:type() == "parenthesized_expression" then
    return vim.iter(value:iter_children()):any(function(child)
      return is_global(child, name, code, checked)
    end)
  elseif value:type() == "function_call" then
    -- `assert` returns what it checks. Other functions may return anything.
    local callee, arg = value:field("name")[1], value:field("arguments")[1]:named_child(0)
    return arg ~= nil and vim.treesitter.get_node_text(callee, code) == "assert" and is_global(arg, name, code, checked)
  elseif value:type() == "binary_expression" then
    -- Such as `vim or {}`.
    return vim.iter({ value:field("left")[1], value:field("right")[1] }):any(function(side)
      return is_global(side, name, code, checked)
    end)
  end
  return is_global_field(value, name, code, checked)
    or (vim.treesitter.get_node_text(value, code) == name and refers_to_global(value, code, checked))
end

---@param code string
---@return boolean
function M.uses_neovim(code)
  -- Most files of other projects never mention it, so don't parse those.
  if not code:find("vim", 1, true) then
    return false
  end
  local tree = assert(vim.treesitter.get_string_parser(code, "lua"):parse())[1]
  local checked = {}
  for _, node in FIELD_READS:iter_captures(tree:root(), code) do
    if is_global(node, "vim", code, checked) then
      return true
    end
  end
  return false
end

return M
