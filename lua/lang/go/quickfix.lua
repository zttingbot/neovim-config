---Quickfix list of the places a failed Go command names.
---
---These come from compile errors, test failures and the trace of a panic.

local M = {}

---@type integer?
local list_id

---Whether a file belongs to Go itself or to a downloaded dependency.
---@param path string
---@return boolean
local function is_library(path)
  local goroot = path:match("^(.*)/src/")
  return path:find("/pkg/mod/", 1, true) ~= nil
    or (goroot ~= nil and vim.fn.filereadable(goroot .. "/src/runtime/panic.go") == 1)
end

---@param line string
---@param cwd string folder that relative paths start from
---@return vim.quickfix.entry?
local function parse_line(line, cwd)
  -- Drop what can surround a place: colors, the terminal's line endings and
  -- the prefix of errors from `go vet`, which `go test` runs first.
  line = line:gsub("\27%[[%d;]*m", ""):gsub("\r", ""):gsub("^vet: ", "")
  local file, lnum, rest = line:match("^%s*(%S.-):(%d+)(.*)$")
  if not file then
    return
  end
  -- Lines of a panic's trace: a tab, the full path and, unless the call was
  -- inlined, an offset such as ` +0x88`.
  local in_trace = vim.startswith(line, "\t/") and (rest == "" or rest:find("^ %+0x") ~= nil)
  if not in_trace and not vim.startswith(rest, ":") then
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

---Show the places these lines name, replacing those of the last command. Other
---lists, such as grep results, are kept: `:colder` returns to them.
---@param lines string[] empty to only clear the last command's places
---@param cwd string
---@param title string
---@return integer count
function M.update(lines, cwd, title)
  local items = {}
  for _, line in ipairs(lines) do
    -- Appends nothing when the line names no place.
    items[#items + 1] = parse_line(line, cwd)
  end
  local is_ours = list_id ~= nil and vim.fn.getqflist({ id = 0 }).id == list_id
  if #items > 0 or is_ours then
    vim.fn.setqflist({}, is_ours and "r" or " ", { title = title, items = items })
    list_id = vim.fn.getqflist({ id = 0 }).id
  end
  return #items
end

return M
