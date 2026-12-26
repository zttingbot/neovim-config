---Finds the places that the output of a failed Go command names.
---
---These come from compile errors, test failures and the traces of panics and
---data races.

local M = {}

---Whether a file belongs to Go itself or to a downloaded dependency.
---@param path string
---@return boolean
local function is_library(path)
  local goroot = path:match("^(.*)/src/")
  return path:find("/pkg/mod/", 1, true) ~= nil
    or (goroot ~= nil and vim.fn.filereadable(goroot .. "/src/runtime/panic.go") == 1)
end

---Place a line names, if any.
---@param line string without colors and line endings
---@param cwd string folder that relative paths start from
---@return vim.quickfix.entry?
function M.parse_line(line, cwd)
  -- `go test` runs `go vet` first, which starts its errors with this.
  line = line:gsub("^vet: ", "")
  local file, lnum, rest = line:match("^%s*(%S.-):(%d+)(.*)$")
  if not file then
    return
  end
  -- Lines of a trace: an indent, the full path and, unless the call was inlined,
  -- an offset such as ` +0x88`.
  local in_trace = line:find("^%s+/") ~= nil and (rest == "" or rest:find("^ %+0x") ~= nil)
  if not in_trace and not vim.startswith(rest, ":") then
    return
  end
  -- Names a place in Go's own code. The trace before it has the real ones.
  if rest == ": race detected during execution of test" then
    return
  end
  local path = vim.fs.normalize(vim.startswith(file, "/") and file or vim.fs.joinpath(cwd, file))
  if vim.fn.filereadable(path) == 0 or (in_trace and is_library(path)) then
    return
  end
  local col, text = rest:match("^:(%d+):%s*(.*)$")
  return {
    filename = path,
    lnum = tonumber(lnum),
    col = tonumber(col),
    text = in_trace and "called from here" or text or rest:match("^:%s*(.*)$"),
  }
end

return M
