---The parts that `lua/langs/languages/lua.lua` puts together: what a command
---acts on, how to run it and what to debug.
---
---Commands run from the project's folder, whatever Neovim's current directory
---is. `lua/langs/adapters/lua/interpreter.lua` finds what runs them, and
---explains which projects are supported and what they must have installed. The
---files in `lua/langs/adapters/lua/scripts/` aren't modules to load: the Lua
---that runs the project's code reads them, not this Neovim.

local errors = require("langs.adapters.lua.errors")
local interpreter = require("langs.adapters.lua.interpreter")

local M = {
  busted = require("langs.adapters.lua.test.busted"),
  neovim = require("langs.adapters.lua.test.neovim"),
  parse_line = errors.parse_line,
  explain = errors.explain,
}

---@class user.lua.File: user.langs.Target
---@field arg string path from `cwd`
---@field cwd string the project's folder, or the file's own outside a project
---@field test? string file to test, instead of the whole project
---@field filter? string Lua pattern for the full names of the tests to run
---@field test_tool user.lua.TestTool

---@class user.lua.TestTool: user.langs.TestTool
---@field test fun(file: user.lua.File, extra: string[]): user.langs.Command
---@field debug_arguments fun(file: user.lua.File, launcher: string): string[]?, string? command that `launcher` debugs, or nothing and the reason

---Functions that define a group of tests.
local GROUPS = { "describe", "context", "insulate", "expose" }

---Functions that define a test.
local TESTS = { "it", "spec", "test", "pending" }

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
      -- In Neovim's framework these are fields of a module, by habit named `t`.
      local func = vim.treesitter.get_node_text(node:field("name")[1], buf):gsub("^t%.", "")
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

---Find what a command acts on: the file, project or test at the cursor.
---@param context user.langs.Context
---@return user.lua.File?
---@return string? reason there is none
function M.target(context)
  local filter
  if context.scope == "cursor" then
    filter = test_around(context.node, context.buf)
    if not filter then
      return nil, "The cursor isn't in a test"
    end
  end
  local arg = assert(vim.fs.relpath(context.root, context.path))
  return {
    path = context.path,
    arg = arg,
    cwd = context.root,
    test = context.scope ~= "project" and arg or nil,
    filter = filter,
  }
end

---@param file user.lua.File
---@return user.langs.Command
function M.run(file)
  local args = interpreter.run(file)
  return { args = args, cwd = file.cwd, title = vim.fs.basename(args[1]) .. " " .. file.arg }
end

---Quote an argument for `sh`, which the debugger starts whatever `'shell'` is.
---@param arg string
---@return string
local function quote(arg)
  return "'" .. arg:gsub("'", [['\'']]) .. "'"
end

---Script that runs the code in the debugger.
---@return string
local function launcher()
  return vim.api.nvim_get_runtime_file("lua/langs/adapters/lua/scripts/run_debugged.lua", false)[1]
end

---@param file user.lua.File
---@param args string[]
---@return table
local function debug_settings(file, args)
  return {
    cwd = file.cwd,
    program = { command = args[1] },
    args = vim.tbl_map(quote, vim.list_slice(args, 2)),
    -- Don't step into the launcher when the code ends.
    ignorePatterns = { "/run_debugged%.lua$" },
  }
end

---`lua/plugins/debug/local-lua-debugger.lua` starts the debugger for these.
---@type user.langs.Debug
M.debug = {
  type = "lua-local",

  ---The current file, from the project's folder, as running it does.
  ---@param file user.lua.File
  unit = function(file)
    return debug_settings(file, interpreter.run(file, launcher()))
  end,

  ---Only one test or group.
  ---@param file user.lua.File
  test = function(file)
    local args, reason = file.test_tool.debug_arguments(file, launcher())
    if not args then
      return nil, reason
    end
    return debug_settings(file, args)
  end,
}

return M
