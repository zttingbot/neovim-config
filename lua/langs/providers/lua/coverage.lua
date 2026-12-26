---Reads the coverage report that LuaCov writes when busted ends.
---
---`lua/langs/providers/lua/scripts/luacov_config.lua` sets its format, and
---`lua/langs/coverage.lua` marks the lines.

---@type user.langs.Coverage
local M = {}

local base = vim.fs.joinpath(vim.fn.stdpath("run"), ("lua-cover-%d"):format(vim.fn.getpid()))
local report = base .. ".report"
local stats = base .. ".stats"

local config = vim.api.nvim_get_runtime_file("lua/langs/providers/lua/scripts/luacov_config.lua", false)[1]

M.args = { "--coverage", "--coverage-config-file=" .. config }

---Keeps LuaCov's files out of the project.
M.env = { NVIM_LUACOV_REPORT = report, NVIM_LUACOV_STATS = stats }

---Delete the report and stats of the last run. LuaCov would add to old stats.
function M.clear()
  vim.fn.delete(report)
  vim.fn.delete(stats)
end

---Covered and missed lines from the last test run. The reporter in
---`lua/langs/providers/lua/scripts/luacov_config.lua` writes each as `12:1:src/app.lua`:
---line 12 of that file ran. A 0 means it was missed.
---@param file user.lua.File
---@return user.langs.CoveredLines?
function M.read(file)
  -- A run without LuaCov writes none.
  local text = vim.fn.filereadable(report) == 1 and vim.fn.readfile(report)
  M.clear()
  if not text then
    return
  end
  local lines = {}
  for _, line in ipairs(text) do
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
