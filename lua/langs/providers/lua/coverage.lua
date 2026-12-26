---Reads the coverage report that LuaCov writes when busted ends.
---
---`lua/langs/providers/lua/scripts/luacov_config.lua` sets its format, and
---`lua/langs/coverage.lua` marks the lines.

---@type user.langs.Coverage
local M = {}

---@param folder string
---@return string
local function report_in(folder)
  return vim.fs.joinpath(folder, "report")
end

function M.args()
  local config = vim.api.nvim_get_runtime_file("lua/langs/providers/lua/scripts/luacov_config.lua", false)[1]
  return { "--coverage", "--coverage-config-file=" .. config }
end

---Keeps LuaCov's files out of the project.
function M.env(folder)
  return { NVIM_LUACOV_REPORT = report_in(folder), NVIM_LUACOV_STATS = vim.fs.joinpath(folder, "stats") }
end

---Covered and missed lines from the last test run. The reporter in
---`lua/langs/providers/lua/scripts/luacov_config.lua` writes each as
---`12:1:src/app.lua`: line 12 of that file ran. A 0 means it was missed.
---@param file user.lua.File
---@param folder string
---@return user.langs.CoveredLines?
function M.read(file, folder)
  local report = report_in(folder)
  -- A run without LuaCov writes none.
  if vim.fn.filereadable(report) == 0 then
    return
  end
  local lines = {}
  for _, line in ipairs(vim.fn.readfile(report)) do
    local lnum, ran, name = line:match("^(%d+):([01]):(.+)$")
    if lnum then
      local path = vim.fs.normalize(vim.startswith(name, "/") and name or vim.fs.joinpath(file.cwd, name))
      lines[path] = lines[path] or {}
      -- A file may be loaded by two names, such as `./a.lua` and `a.lua`.
      lines[path][tonumber(lnum)] = lines[path][tonumber(lnum)] or ran == "1"
    end
  end
  return lines
end

return M
