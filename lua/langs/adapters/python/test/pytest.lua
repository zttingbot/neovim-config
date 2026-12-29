---pytest, which tests every project that no other tool takes. It also runs
---`unittest` tests, so Python's built-in framework needs no file of its own.
---
---Tests need pytest in the project's environment, and coverage needs pytest-cov
---too.
---@see https://docs.pytest.org/en/stable/how-to/usage.html

---@class user.python.Pytest: user.python.TestTool
local M = { name = "pytest" }

---Files pytest reads its settings from, and the section they must have for
---that. Without it they may only configure another tool, such as Flake8.
---@type table<string, string>
local SETTINGS_FILES = {
  ["pytest.toml"] = "",
  [".pytest.toml"] = "",
  ["pytest.ini"] = "",
  [".pytest.ini"] = "",
  ["pyproject.toml"] = "^%s*%[%s*tool%s*%.%s*pytest%s*[%].]",
  ["tox.ini"] = "^%[pytest%]",
  ["setup.cfg"] = "^%[tool:pytest%]",
}

---@param name string
---@param dir string
---@return boolean
local function configures_pytest(name, dir)
  local section = SETTINGS_FILES[name]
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
function M.root(path)
  return vim.fs.root(path, configures_pytest)
    or vim.fs.root(path, "pyproject.toml")
    or vim.fs.root(path, "setup.py")
    -- pytest stops here, but these are a better guess than the file's folder.
    or vim.fs.root(path, { { "tox.ini", "setup.cfg" } })
    or vim.fs.dirname(path)
end

---Whether the settings files of a file's project mention any of these texts.
---@param path string
---@param texts string[]
---@return boolean
function M.is_configured_with(path, texts)
  local root = M.root(path)
  return vim.iter(vim.tbl_keys(SETTINGS_FILES)):any(function(name)
    local file = vim.fs.joinpath(root, name)
    return vim.fn.filereadable(file) == 1
      and vim.iter(io.lines(file)):any(function(line)
        return vim.iter(texts):any(function(text)
          return line:find(text, 1, true) ~= nil
        end)
      end)
  end)
end

---pytest's name for a test, such as `test_a.py::TestA::test_b`. Parameters are
---only known at run time, so a parametrized test runs with all of them.
---@param path string from the project's folder
---@param names string[] classes and function, outermost first; empty for the file
---@return string
function M.test_name(path, names)
  return table.concat(vim.list_extend({ path }, names), "::")
end

---Test what `file.test` names, or the project when it isn't set.
---@param file user.python.File
---@param extra string[] more arguments for pytest
---@return user.langs.Command
function M.test(file, extra)
  -- As a module, so tests can import from the project's folder.
  local args = vim.list_extend({ file.python, "-m", "pytest" }, extra)
  table.insert(args, file.test)
  return { args = args, cwd = file.cwd, title = "pytest" .. (file.test and " " .. file.test or "") }
end

---Test only what failed last time, or everything when nothing did.
---@param project user.python.File with no `test`
---@return user.langs.Command
function M.test_last_failures(project)
  local command = M.test(project, { "--last-failed" })
  command.title = "pytest --last-failed"
  return command
end

---What debugpy starts to run the same tests as `test`.
---@param file user.python.File
---@return table
function M.debug(file)
  -- `-s` shows what the test prints while it runs.
  return { module = "pytest", args = { "-s", file.test } }
end

---@param folder string
---@return string
local function report_in(folder)
  return vim.fs.joinpath(folder, "report.json")
end

---@type user.langs.Coverage
M.coverage = {
  args = function(folder)
    -- `--cov` comes first, because it would take a path after it as its value.
    return { "--cov", "--cov-report=json:" .. report_in(folder) }
  end,

  ---Keeps the data file, `.coverage`, out of the project.
  env = function(folder)
    return { COVERAGE_FILE = vim.fs.joinpath(folder, "data") }
  end,

  ---@param file user.python.File
  read = function(file, folder)
    local report = report_in(folder)
    -- A run that finds no tests may write none.
    if vim.fn.filereadable(report) == 0 then
      return
    end
    local files = vim.json.decode(table.concat(vim.fn.readfile(report), "\n")).files
    local lines = {}
    for name, measured in pairs(files) do
      local path = vim.fs.normalize(vim.startswith(name, "/") and name or vim.fs.joinpath(file.cwd, name))
      lines[path] = {}
      for _, lnum in ipairs(measured.executed_lines) do
        lines[path][lnum] = true
      end
      for _, lnum in ipairs(measured.missing_lines) do
        lines[path][lnum] = false
      end
    end
    return lines
  end,
}

return M
