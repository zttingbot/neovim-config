---The parts that `lua/langs/languages/python.lua` puts together: what a command
---acts on, how to run it and what to debug.
---
---Commands run from the project's folder, whatever Neovim's current directory
---is, with the interpreter that `lua/langs/adapters/python/interpreter.lua`
---finds.

local errors = require("langs.adapters.python.errors")
local interpreter = require("langs.adapters.python.interpreter")
local pytest = require("langs.adapters.python.test.pytest")

local M = {
  django = require("langs.adapters.python.test.django"),
  pytest = pytest,
  parse_line = errors.parse_line,
  explain = errors.explain,
}

---@class user.python.File: user.langs.Target
---@field arg string path from `cwd`
---@field cwd string the project's folder, or the file's own outside a project
---@field python string
---@field test? string what to test, as the test tool calls it, instead of the whole project
---@field test_tool user.python.TestTool

---@class user.python.TestTool: user.langs.TestTool
---@field test fun(file: user.python.File, extra: string[]): user.langs.Command
---@field test_name fun(path: string, names: string[]): string how it calls a file, or the classes and function in it
---@field debug fun(file: user.python.File): table what debugpy starts to run only `file.test`

---Classes and functions around a node, outermost first.
---@param node TSNode?
---@return TSNode[]
local function definitions_around(node)
  local definitions = {}
  while node do
    -- Decorators are outside the definition they belong to.
    local definition = node:type() == "decorated_definition" and node:field("definition")[1] or node
    local is_definition = vim.list_contains({ "class_definition", "function_definition" }, definition:type())
    if is_definition and not (definitions[1] and definitions[1]:equal(definition)) then
      table.insert(definitions, 1, definition)
    end
    node = node:parent()
  end
  return definitions
end

---Names of the test at the cursor and the classes around it, outermost first.
---Only the class when the cursor is in none of its methods, and none outside
---functions and classes. Projects can configure which of those are tests, so
---only the test tool can tell.
---@param context user.langs.Context
---@return string[]
local function names_at_cursor(context)
  local names = {}
  for _, definition in ipairs(definitions_around(context.node)) do
    local name_node = definition:field("name")[1]
    table.insert(names, name_node and vim.treesitter.get_node_text(name_node, context.buf) or "")
    if definition:type() == "function_definition" then
      -- What is defined inside a test isn't a test.
      break
    end
  end
  return names
end

---Find what a command acts on: the file, project or test at the cursor.
---@param context user.langs.Context
---@return user.python.File?
---@return string? reason there is none
function M.target(context)
  local arg = assert(vim.fs.relpath(context.root, context.path))
  local names = context.scope == "cursor" and names_at_cursor(context) or {}
  if context.scope == "cursor" and #names == 0 then
    return nil, "The cursor isn't in a test"
  end
  return {
    path = context.path,
    arg = arg,
    cwd = context.root,
    python = interpreter.find(context.path),
    test = context.scope ~= "project" and context.test_tool.test_name(arg, names) or nil,
  }
end

---@param file user.python.File
---@return user.langs.Command
function M.run(file)
  return { args = { file.python, file.arg }, cwd = file.cwd, title = "python " .. file.arg }
end

---@param name string
---@param path string
---@return string
function M.find_program(name, path)
  return name == "python" and interpreter.find(path) or name
end

---@param file user.python.File
---@return user.langs.Command?
---@return string? reason there is none
function M.test_last_failures(file)
  if file.test_tool ~= pytest then
    return nil, ("Only pytest knows the last failures, but these tests run with `%s`"):format(file.test_tool.name)
  end
  return pytest.test_last_failures(file)
end

---debugpy's default console can't answer `input()`.
local CONSOLE = "integratedTerminal"

---`lua/plugins/debug/nvim-dap-python.lua` starts debugpy for these.
---@type user.langs.Debug
M.debug = {
  type = "python",

  ---The current file, from the project's folder, as running it does.
  ---@param file user.python.File
  unit = function(file)
    return {
      program = vim.fs.joinpath(file.cwd, file.arg),
      cwd = file.cwd,
      pythonPath = file.python,
      console = CONSOLE,
    }
  end,

  ---Only one test or class.
  ---@param file user.python.File
  test = function(file)
    return vim.tbl_extend("error", file.test_tool.debug(file), {
      cwd = file.cwd,
      pythonPath = file.python,
      console = CONSOLE,
    })
  end,
}

---What to debug to run a module, as `python -m <name>` does.
---@param name string
---@return table
function M.debug_module(name)
  return {
    module = name,
    -- A module runs from the current directory, and the open file may belong to
    -- another project.
    pythonPath = function()
      return interpreter.find(vim.fn.getcwd())
    end,
    console = CONSOLE,
  }
end

return M
