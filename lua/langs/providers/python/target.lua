---What a Python command acts on: the file, project or test at the cursor.

local interpreter = require("langs.providers.python.interpreter")

local M = {}

---Filetypes to save before Python reads them from disk.
M.filetypes = { "python" }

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

---The current file. Warns when the buffer has none.
---@return user.python.File?
local function current_file()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" or vim.bo.buftype ~= "" then
    vim.notify("This buffer isn't a file on disk", vim.log.levels.WARN)
    return
  end
  path = vim.fs.normalize(vim.fs.abspath(path))
  local cwd = project_folder(path)
  return { arg = assert(vim.fs.relpath(cwd, path)), cwd = cwd, python = interpreter.find(path) }
end

---Classes and functions around the cursor, outermost first.
---@return TSNode[]
local function definitions_at_cursor()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  -- The indent before a method is outside it.
  local indent = #vim.api.nvim_get_current_line():match("^%s*")
  local node = vim.treesitter.get_node({ pos = { row - 1, math.max(col, indent) } })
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
---only known at run time, so a parametrized test runs with all of them. Warns
---outside functions and classes. Projects can configure which of those are
---tests, so only pytest can tell.
---@param file user.python.File
---@return string?
local function current_test(file)
  local parser = vim.treesitter.get_parser(0, "python", { error = false })
  if not parser then
    vim.notify("Finding the test needs the Python treesitter parser: `:TSInstall python`", vim.log.levels.WARN)
    return
  end
  parser:parse()
  local names = { file.arg }
  for _, definition in ipairs(definitions_at_cursor()) do
    local name_node = definition:field("name")[1]
    local name = name_node and vim.treesitter.get_node_text(name_node, 0) or ""
    table.insert(names, name)
    if definition:type() == "function_definition" then
      -- What is defined inside a test isn't a test.
      break
    end
  end
  if #names > 1 then
    return table.concat(names, "::")
  end
  vim.notify("The cursor isn't in a test", vim.log.levels.WARN)
end

---Find what a command acts on. Warns when there is nothing.
---@param scope user.langs.Scope
---@return user.python.File?
function M.find(scope)
  local file = current_file()
  if file and scope == "unit" then
    file.test = file.arg
  elseif file and scope == "cursor" then
    file.test = current_test(file)
    return file.test and file or nil
  end
  return file
end

return M
