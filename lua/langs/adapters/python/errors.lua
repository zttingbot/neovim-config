---Finds the places that the output of a failed Python command names.
---
---These come from tracebacks and from pytest's own, shorter format. Also
---explains failures caused by a missing package, or by testing something that
---isn't a test.

local M = {}

---Whether a file belongs to Python itself or to an installed package.
---@param path string
---@return boolean
local function is_library(path)
  return path:find("/lib%d*/python3%.%d+t?/") ~= nil
end

---Place a line names, if any.
---@param line string without colors and line endings
---@param cwd string folder that relative paths start from
---@return user.langs.Place?
function M.parse_line(line, cwd)
  -- pytest puts `E` before a traceback it quotes, and Python puts `|` before
  -- those in an exception group.
  local file, lnum, text = line:match('^[E|%s]*File "(.-)", line (%d+)(.*)$')
  if file then
    text = text:gsub("^, ", "")
  else
    file, lnum, text = line:match("^(%S.-):(%d+):%s*(.*)$")
  end
  if not file then
    return
  end
  local path = vim.fs.normalize(vim.startswith(file, "/") and file or vim.fs.joinpath(cwd, file))
  if vim.fn.filereadable(path) == 0 or is_library(path) then
    return
  end
  return { filename = path, lnum = tonumber(lnum), text = text ~= "" and text or nil }
end

---Reason for a failure to run the tests at all.
---@param lines string[]
---@return string?
function M.explain(lines)
  for _, line in ipairs(lines) do
    if line:find("No module named pytest%s*$") then
      return "this project's Python doesn't have pytest"
    elseif line:find("unrecognized arguments:.* %-%-cov") then
      return "this project's Python doesn't have pytest-cov"
    elseif line:find("Couldn't import Django", 1, true) then
      return "this project's Python doesn't have Django"
    elseif line:find("No module named fastapi%s*$") or line:find('install "fastapi[standard]"', 1, true) then
      return "this project's Python doesn't have `fastapi[standard]`"
    elseif line:find("ERROR: not found: .*::") then
      return "pytest doesn't see a test here"
    end
  end
end

return M
