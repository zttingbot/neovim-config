---What a Lua command acts on: the file, project or test at the cursor.
---
---Also builds the commands that run and test it, which the debugger shares.

local files = require("langs.files")
local interpreter = require("langs.providers.lua.interpreter")

local M = {}

---Filetypes to save before Lua reads them from disk.
M.filetypes = { "lua" }

---busted's functions that define a group of tests.
local GROUPS = { "describe", "context", "insulate", "expose" }

---busted's functions that define a test.
local TESTS = { "it", "spec", "test", "pending" }

---@class user.lua.File: user.langs.Target
---@field arg string path from `cwd`
---@field cwd string the project's folder, or the file's own outside a project
---@field interpreter string[]
---@field test? string file that busted should run, instead of the whole project
---@field filter? string Lua pattern for the full names of the tests to run

---The project's folder, or the file's own outside a project.
---@param path string
---@return string
local function project_folder(path)
  return vim.fs.root(path, ".busted")
    or vim.fs.root(path, function(name)
      return vim.endswith(name, ".rockspec")
    end)
    or vim.fs.root(path, function(name, dir)
      return name == "spec" and vim.fn.isdirectory(vim.fs.joinpath(dir, name)) == 1
    end)
    or vim.fs.dirname(path)
end

---The current file, without its interpreter. Warns when the buffer has none.
---@return { arg: string, cwd: string, path: string }?
local function current_file()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" or vim.bo.buftype ~= "" then
    vim.notify("This buffer isn't a file on disk", vim.log.levels.WARN)
    return
  end
  path = vim.fs.normalize(vim.fs.abspath(path))
  local cwd = project_folder(path)
  return { arg = assert(vim.fs.relpath(cwd, path)), cwd = cwd, path = path }
end

---Pattern for the name a test or group is given. Matches anything when the name
---is only known at run time, as for tests defined in a loop.
---@param call TSNode
---@return string
local function name_pattern(call)
  local arg = call:field("arguments")[1]:named_child(0)
  if not arg or arg:type() ~= "string" then
    return ".*"
  end
  -- Let Lua read the literal, with its escapes and long brackets. Fails on an
  -- invalid escape, such as one half typed.
  local literal = loadstring("return " .. vim.treesitter.get_node_text(arg, 0))
  return literal and vim.pesc(literal()) or ".*"
end

---Pattern for the full name of the test at the cursor, which starts with the
---names of the groups around it. Matches a whole group when the cursor is in
---none of its tests. Tests with the same full name all run. Warns when there is
---no test.
---@return string?
local function current_test()
  -- Neovim comes with this parser, so it can't be missing.
  vim.treesitter.get_parser(0, "lua"):parse()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  -- The indent before a test is outside it.
  local indent = #vim.api.nvim_get_current_line():match("^%s*")
  local node = vim.treesitter.get_node({ pos = { row - 1, math.max(col, indent) } })
  local names = {}
  local in_test = false
  while node do
    if node:type() == "function_call" then
      local func = vim.treesitter.get_node_text(node:field("name")[1], 0)
      if vim.list_contains(TESTS, func) then
        -- What is defined inside a test isn't a test.
        names, in_test = { name_pattern(node) }, true
      elseif vim.list_contains(GROUPS, func) then
        table.insert(names, 1, name_pattern(node))
      end
    end
    node = node:parent()
  end
  if #names > 0 then
    return "^" .. table.concat(names, " ") .. (in_test and "$" or " ")
  end
  vim.notify("The cursor isn't in a test", vim.log.levels.WARN)
end

---Find what a command acts on, and save. Warns when there is nothing or a file
---can't be saved.
---@param scope user.langs.Scope
---@return user.lua.File?
function M.find(scope)
  local file = current_file()
  local filter = file and scope == "cursor" and current_test() or nil
  if not file or (scope == "cursor" and not filter) then
    return
  end
  -- The interpreter depends on the code, which is read from disk.
  if not files.save(M.filetypes) then
    return
  end
  return {
    arg = file.arg,
    cwd = file.cwd,
    interpreter = interpreter.find(file.path),
    test = scope ~= "project" and file.arg or nil,
    filter = filter,
  }
end

---@param file user.lua.File
---@return string[]
function M.run_command(file)
  local args = vim.list_slice(file.interpreter)
  table.insert(args, file.arg)
  return args
end

---@param file user.lua.File
---@param extra string[]
---@return string[]
function M.test_command(file, extra)
  local script = vim.api.nvim_get_runtime_file("lua/langs/providers/lua/scripts/run_busted.lua", false)[1]
  local args = vim.list_slice(file.interpreter)
  -- `--ignore-lua`, because the project's `.busted` may switch to another
  -- interpreter. `--verbose` adds tracebacks, which name the line of the test
  -- when the error is in the code it calls.
  vim.list_extend(args, { script, "--ignore-lua", "--verbose" })
  vim.list_extend(args, extra)
  if file.filter then
    table.insert(args, "--filter=" .. file.filter)
  end
  -- Without a file, busted runs what `.busted` says, or else `spec/`.
  table.insert(args, file.test)
  return args
end

return M
