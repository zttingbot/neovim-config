---Tells whether Lua code needs Neovim, because it uses the global `vim`.
---
---A script may have its own variable with that name, so this follows Lua's
---scopes to what each `vim` refers to.

local M = {}

---Where code reads a field of `vim`. A text search would also find it in
---strings and comments, and in fields of other tables with that name.
local FIELD_READS = vim.treesitter.query.parse(
  "lua",
  [[
    (dot_index_expression table: (identifier) @name (#eq? @name "vim"))
    (bracket_index_expression table: (identifier) @name (#eq? @name "vim"))
  ]]
)

---Position of `vim` among the names a node declares.
---@param node TSNode? list of variables or parameters, or a loop's clause
---@param code string
---@return integer?
local function position_of_vim(node, code)
  for i, name in ipairs(node and node:field("name") or {}) do
    if vim.treesitter.get_node_text(name, code) == "vim" then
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

---Whether a statement declares a local `vim`.
---@param statement TSNode
---@param code string
---@return boolean
---@return TSNode? value what it is set to, if anything
local function declares_vim(statement, code)
  if statement:type() == "function_declaration" then
    return child_of_type(statement, "local") ~= nil and position_of_vim(statement, code) ~= nil
  elseif statement:type() ~= "variable_declaration" then
    return false
  end
  -- `local vim` alone has no assignment.
  local assignment = child_of_type(statement, "assignment_statement")
  local position = position_of_vim(child_of_type(assignment or statement, "variable_list"), code)
  local values = assignment and child_of_type(assignment, "expression_list")
  return position ~= nil, position and values and values:field("value")[position]
end

---Last statement in a block that declares a local `vim`.
---@param block TSNode
---@param before TSNode? only look at the statements before this one
---@param code string
---@return boolean found
---@return TSNode? value
local function find_in_block(block, before, code)
  local found, value = false, nil
  for statement in block:iter_children() do
    if before and statement:equal(before) then
      break
    end
    local declares, new_value = declares_vim(statement, code)
    if declares then
      found, value = true, new_value
    end
  end
  return found, value
end

---Find the local variable that a `vim` refers to.
---@param node TSNode
---@param code string
---@return boolean found
---@return TSNode? value what it is set to, if that is known
local function find_local(node, code)
  local child, parent = node, node:parent()
  while parent do
    local type = parent:type()
    local body = parent:field("body")[1]
    local in_body = body ~= nil and body:equal(child)
    local found, value = false, nil
    if type == "block" or type == "chunk" then
      found, value = find_in_block(parent, child, code)
    elseif type == "repeat_statement" and body and not in_body then
      -- The condition after `until` sees the variables of the body.
      found, value = find_in_block(body, nil, code)
    elseif type == "for_statement" and in_body then
      local clause = parent:field("clause")[1]
      -- `for i = 1, 2` has the name itself, `for a, b in` a list of them.
      found = position_of_vim(clause, code) ~= nil
        or position_of_vim(child_of_type(clause, "variable_list"), code) ~= nil
    elseif (type == "function_declaration" or type == "function_definition") and in_body then
      -- A local function can call itself.
      found = position_of_vim(parent:field("parameters")[1], code) ~= nil or declares_vim(parent, code)
    end
    if found then
      return true, value
    end
    child, parent = parent, parent:parent()
  end
  return false
end

local is_neovim

---Whether a `vim` is Neovim's, also through a local such as `local vim = vim`.
---@param node TSNode
---@param code string
---@return boolean
local function refers_to_neovim(node, code)
  local found, value = find_local(node, code)
  if not found then
    return true
  end
  return value ~= nil and is_neovim(value, code)
end

---Whether a value is, or may be, Neovim's `vim`.
---@param value TSNode
---@param code string
---@return boolean
function is_neovim(value, code)
  if value:type() == "parenthesized_expression" then
    return vim.iter(value:iter_children()):any(function(child)
      return is_neovim(child, code)
    end)
  elseif value:type() == "function_call" then
    -- `assert` returns what it checks. Other functions may return anything.
    local name, arg = value:field("name")[1], value:field("arguments")[1]:named_child(0)
    return arg ~= nil and vim.treesitter.get_node_text(name, code) == "assert" and is_neovim(arg, code)
  elseif value:type() == "binary_expression" then
    -- Such as `vim or {}`.
    return vim.iter({ value:field("left")[1], value:field("right")[1] }):any(function(side)
      return is_neovim(side, code)
    end)
  end
  local text = vim.treesitter.get_node_text(value, code)
  return text == "_G.vim" or (text == "vim" and refers_to_neovim(value, code))
end

---@param code string
---@return boolean
function M.uses_neovim(code)
  -- Most files of other projects never mention it, so don't parse those.
  if not code:find("vim", 1, true) then
    return false
  end
  local tree = assert(vim.treesitter.get_string_parser(code, "lua"):parse())[1]
  for _, node in FIELD_READS:iter_captures(tree:root(), code) do
    if refers_to_neovim(node, code) then
      return true
    end
  end
  return false
end

return M
