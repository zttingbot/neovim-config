---What a Python command acts on: the file, project or test at the cursor.

local interpreter = require("langs.providers.python.interpreter")

local M = {}

---Files pytest reads its settings from, and the section they must have for that.
---Without it they may only configure another tool, such as Flake8.
---@type table<string, string>
local PYTEST_SECTIONS = {
  ["pytest.toml"] = "",
  [".pytest.toml"] = "",
  ["pytest.ini"] = "",
  [".pytest.ini"] = "",
  ["pyproject.toml"] = "^%s*%[%s*tool%s*%.%s*pytest%s*[%].]",
  ["tox.ini"] = "^%[pytest%]",
  ["setup.cfg"] = "^%[tool:pytest%]",
}

---@class user.python.File: user.langs.Target
---@field arg string path from `cwd`
---@field cwd string the project's folder, or the file's own outside a project
---@field python string
---@field test? string what pytest should run, instead of the whole project

---@param name string
---@param dir string
---@return boolean
local function configures_pytest(name, dir)
  local section = PYTEST_SECTIONS[name]
  local path = vim.fs.joinpath(dir, name)
  if not section or vim.fn.filereadable(path) == 0 then
    return false
  end
  return section == "" or vim.iter(io.lines(path)):any(function(line)
    return line:find(section) ~= nil
  end)
end

---The project's folder, or the file's own outside a project. Looks for the same
---files in the same order as pytest, so a test run covers the whole project.
---@see https://docs.pytest.org/en/stable/reference/customize.html
---@param path string
---@return string
local function project_folder(path)
  return vim.fs.root(path, configures_pytest)
    or vim.fs.root(path, "pyproject.toml")
    or vim.fs.root(path, "setup.py")
    -- pytest stops here, but these are a better guess than the file's folder.
    or vim.fs.root(path, { { "tox.ini", "setup.cfg" } })
    or vim.fs.dirname(path)
end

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

---pytest's name for the test at the cursor, such as `test_a.py::TestA::test_b`.
---Names a whole class when the cursor is in none of its methods. Parameters are
---only known at run time, so a parametrized test runs with all of them. Nothing
---outside functions and classes. Projects can configure which of those are
---tests, so only pytest can tell.
---@param file string
---@param context user.langs.Context
---@return string?
local function current_test(file, context)
  local names = { file }
  for _, definition in ipairs(definitions_around(context.node)) do
    local name_node = definition:field("name")[1]
    local name = name_node and vim.treesitter.get_node_text(name_node, context.buf) or ""
    table.insert(names, name)
    if definition:type() == "function_definition" then
      -- What is defined inside a test isn't a test.
      break
    end
  end
  return #names > 1 and table.concat(names, "::") or nil
end

---Find what a command acts on.
---@param context user.langs.Context
---@return user.python.File?
---@return string? reason there is none
function M.find(context)
  local cwd = project_folder(context.path)
  local arg = assert(vim.fs.relpath(cwd, context.path))
  local test
  if context.scope == "unit" then
    test = arg
  elseif context.scope == "cursor" then
    test = current_test(arg, context)
    if not test then
      return nil, "The cursor isn't in a test"
    end
  end
  return { arg = arg, cwd = cwd, python = interpreter.find(context.path), test = test }
end

return M
