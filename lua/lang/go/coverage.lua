---Reads the coverage profile that Go tests write.
---
---`lua/lang/runner/coverage.lua` marks the lines.

---@type user.lang.Coverage
local M = {}

local profile = vim.fs.joinpath(vim.fn.stdpath("run"), ("go-cover-%d.out"):format(vim.fn.getpid()))

M.args = { "-coverprofile=" .. profile }

---Delete the profile of the last run.
function M.clear()
  vim.fn.delete(profile)
end

---Name of the module in a folder, which starts its packages' import paths.
---@param root string
---@return string?
local function module_name(root)
  for line in io.lines(vim.fs.joinpath(root, "go.mod")) do
    local name = line:match('^module%s+"?([^%s"]+)')
    if name then
      return name
    end
  end
end

---Leave out the blank lines and comments that the measured ranges also hold.
---@param result user.lang.CoveredLines
local function drop_lines_without_code(result)
  for path, lines in pairs(result) do
    local source = vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {}
    for lnum, text in ipairs(source) do
      if not text:find("%S") or text:find("^%s*//") then
        lines[lnum] = nil
      end
    end
  end
end

---Read which lines ran from the profile, whose lines look like
---`example.com/app/user/user.go:12.20,14.3 2 0`: a range, its number of
---statements and how often it ran.
---@param pkg user.go.Package
---@return user.lang.CoveredLines
local function read_profile(pkg)
  local prefix = pkg.in_module and (module_name(pkg.cwd) or "") .. "/"
  local result = {}
  for _, line in ipairs(vim.fn.readfile(profile)) do
    local file, first, last, last_col, runs = line:match("^(.+):(%d+)%.%d+,(%d+)%.(%d+) %d+ (%d+)$")
    if file then
      local path
      if prefix and vim.startswith(file, prefix) then
        path = vim.fs.joinpath(pkg.cwd, file:sub(#prefix + 1))
      else
        -- Outside a module there is no import path, only one folder.
        path = vim.fs.joinpath(pkg.dir, vim.fs.basename(file))
      end
      result[path] = result[path] or {}
      -- The end is exclusive, so column 1 leaves that line out.
      for lnum = tonumber(first), tonumber(last) - (last_col == "1" and 1 or 0) do
        -- `if err != nil {` ran even when its body didn't, and is in both
        -- ranges.
        result[path][lnum] = result[path][lnum] or tonumber(runs) > 0
      end
    end
  end
  drop_lines_without_code(result)
  return result
end

---Lines in the profile a test run just wrote.
---@param pkg user.go.Package the tested package, or one in the tested module
---@return user.lang.CoveredLines?
function M.read(pkg)
  -- A run that doesn't compile writes none.
  if vim.fn.filereadable(profile) == 0 then
    return
  end
  local lines = read_profile(pkg)
  M.clear()
  return lines
end

return M
