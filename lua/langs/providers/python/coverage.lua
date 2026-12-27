---Reads the coverage report that pytest-cov writes.
---
---`lua/langs/coverage.lua` marks the lines.

---@type user.langs.Coverage
local M = {}

---@param folder string
---@return string
local function report_in(folder)
  return vim.fs.joinpath(folder, "report.json")
end

function M.args(folder)
  -- `--cov` comes first, because it would take a path after it as its value.
  return { "--cov", "--cov-report=json:" .. report_in(folder) }
end

---Keeps the data file, `.coverage`, out of the project.
function M.env(folder)
  return { COVERAGE_FILE = vim.fs.joinpath(folder, "data") }
end

---Lines in the report a test run just wrote.
---@param file user.python.File
---@param folder string
---@return user.langs.CoveredLines?
function M.read(file, folder)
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
end

return M
