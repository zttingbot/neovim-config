---Reads the coverage report that pytest-cov writes.
---
---`lua/lang/runner/coverage.lua` marks the lines.

---@type user.lang.Coverage
local M = {}

local base = vim.fs.joinpath(vim.fn.stdpath("run"), ("python-cover-%d"):format(vim.fn.getpid()))
local report = base .. ".json"
local data = base .. ".data"

-- `--cov` comes first, because it would take a path after it as its value.
M.args = { "--cov", "--cov-report=json:" .. report }

---Keeps the data file, `.coverage`, out of the project.
M.env = { COVERAGE_FILE = data }

---Delete the report and data of the last run.
function M.clear()
  vim.fn.delete(report)
  vim.fn.delete(data)
end

---Lines in the report a test run just wrote.
---@param file user.python.File
---@return user.lang.CoveredLines?
function M.read(file)
  -- A run that finds no tests may write none.
  local text = vim.fn.filereadable(report) == 1 and table.concat(vim.fn.readfile(report), "\n")
  M.clear()
  if not text then
    return
  end
  local files = vim.json.decode(text).files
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
end

return M
