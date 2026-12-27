---Builds the commands that run and test Lua code, which the debugger shares.
---
---Files must be saved first: the interpreter depends on the code on disk.

local interpreter = require("langs.providers.lua.interpreter")

local M = {}

---@param file user.lua.File
---@param launcher? string script that runs the file, instead of the interpreter
---@return string[]
function M.run(file, launcher)
  local args = interpreter.find(file.path)
  table.insert(args, launcher)
  table.insert(args, file.arg)
  return args
end

---@param file user.lua.File
---@param extra string[]
---@param launcher? string script that runs busted, instead of the interpreter
---@return string[]
function M.test(file, extra, launcher)
  local args = interpreter.find(file.path)
  table.insert(args, launcher)
  -- `--ignore-lua`, because the project's `.busted` may switch to another
  -- interpreter. `--verbose` adds tracebacks, which name the line of the test
  -- when the error is in the code it calls.
  local script = vim.api.nvim_get_runtime_file("lua/langs/providers/lua/scripts/run_busted.lua", false)[1]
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
