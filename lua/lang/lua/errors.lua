---Finds the places that the output of a failed Lua command names.
---
---These come from error messages, tracebacks and busted's failures. Also
---explains failures caused by a missing busted or LuaCov.
---
---busted prints the reason of a pending test like a failure, so it is listed
---too when another test fails.

local M = {}

---Whether a file belongs to an installed package.
---@param path string
---@return boolean
local function is_library(path)
  return path:find("/share/lua/5%.%d/") ~= nil
end

---Find a file by the end of its path. Lua replaces the start of a long path
---with `...`, which is common for modules that Neovim loads for a plugin, by
---their full path.
---@param ending string
---@param cwd string
---@return string?
local function find_shortened(ending, cwd)
  ---@type string?
  local rest = ending
  while rest do
    local path = vim.fs.joinpath(cwd, rest)
    -- Another file may have the same name, so compare the folders above too.
    if vim.endswith(path, ending) and vim.fn.filereadable(path) == 1 then
      return path
    end
    rest = rest:match("/(.*)$")
  end
end

---@param file string as Lua prints it
---@param cwd string
---@return string?
local function find_file(file, cwd)
  local ending = file:match("^%.%.%.(.+)$")
  if ending then
    return find_shortened(ending, cwd)
  end
  local path = vim.fs.normalize(vim.startswith(file, "/") and file or vim.fs.joinpath(cwd, file))
  return vim.fn.filereadable(path) == 1 and path or nil
end

---Place a line names, if any.
---@param line string without colors and line endings
---@param cwd string folder that relative paths start from
---@return vim.quickfix.entry?
function M.parse_line(line, cwd)
  -- busted puts `Error → ` before an error it has no test for.
  local indent, file, lnum, text = line:gsub("^%S+ → ", ""):match("^(%s*)(.-):(%d+):%s*(.*)$")
  local path
  while file and not path do
    path = find_file(file, cwd)
    -- The interpreter puts its name first, such as `lua: ` or
    -- `E5113: Lua chunk: `.
    file = file:match(": (.*)$")
  end
  if not path or is_library(path) then
    return
  end
  local in_trace = indent ~= "" and vim.startswith(text, "in ")
  return { filename = path, lnum = tonumber(lnum), text = in_trace and "called from here" or text }
end

---Reason for a failure to run the tests at all.
---@param lines string[]
---@return string?
function M.explain(lines)
  for _, line in ipairs(lines) do
    if line:find("module 'busted.runner' not found", 1, true) then
      return "this project's Lua doesn't have busted"
    elseif line:find("LuaCov not found on the system", 1, true) then
      return "this project's Lua doesn't have LuaCov"
    end
  end
end

return M
