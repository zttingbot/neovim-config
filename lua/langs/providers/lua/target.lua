---What a Lua command acts on: the file, project or test at the cursor.

local M = {}

---busted's functions that define a group of tests.
local GROUPS = { "describe", "context", "insulate", "expose" }

---busted's functions that define a test.
local TESTS = { "it", "spec", "test", "pending" }

---@class user.lua.File: user.langs.Target
---@field path string
---@field arg string path from `cwd`
---@field cwd string the project's folder, or the file's own outside a project
---@field test? string file that busted should run, instead of the whole project
---@field filter? string Lua pattern for the full names of the tests to run

---The project's folder, or the file's own outside a project.
---@param path string
---@return string
local function project_folder(path)
  return vim.fs.root(path, ".busted")
    or vim.fs.root(path, function(name)
      return vim.endswith(name, ".rockspec")
    end)
    or vim.fs.root(path, function(name, dir)
      return name == "spec" and vim.fn.isdirectory(vim.fs.joinpath(dir, name)) == 1
    end)
    or vim.fs.dirname(path)
end

---Pattern for the name a test or group is given. Matches anything when the name
---is only known at run time, as for tests defined in a loop.
---@param call TSNode
---@param buf integer
---@return string
local function name_pattern(call, buf)
  local arg = call:field("arguments")[1]:named_child(0)
  if not arg or arg:type() ~= "string" then
    return ".*"
  end
  -- Let Lua read the literal, with its escapes and long brackets. Fails on an
  -- invalid escape, such as one half typed.
  local literal = loadstring("return " .. vim.treesitter.get_node_text(arg, buf))
  return literal and vim.pesc(literal()) or ".*"
end

---Pattern for the full name of the test around a node, which starts with the
---names of the groups around it. Matches a whole group when the node is in none
---of its tests. Tests with the same full name all run.
---@param node TSNode?
---@param buf integer
---@return string?
local function test_around(node, buf)
  local names = {}
  local in_test = false
  while node do
    if node:type() == "function_call" then
      local func = vim.treesitter.get_node_text(node:field("name")[1], buf)
      if vim.list_contains(TESTS, func) then
        -- What is defined inside a test isn't a test.
        names, in_test = { name_pattern(node, buf) }, true
      elseif vim.list_contains(GROUPS, func) then
        table.insert(names, 1, name_pattern(node, buf))
      end
    end
    node = node:parent()
  end
  if #names > 0 then
    return "^" .. table.concat(names, " ") .. (in_test and "$" or " ")
  end
end

---Find what a command acts on.
---@param context user.langs.Context
---@return user.lua.File?
---@return string? reason there is none
function M.find(context)
  local filter
  if context.scope == "cursor" then
    filter = test_around(context.node, context.buf)
    if not filter then
      return nil, "The cursor isn't in a test"
    end
  end
  local cwd = project_folder(context.path)
  local arg = assert(vim.fs.relpath(cwd, context.path))
  return {
    path = context.path,
    arg = arg,
    cwd = cwd,
    test = context.scope ~= "project" and arg or nil,
    filter = filter,
  }
end

return M
