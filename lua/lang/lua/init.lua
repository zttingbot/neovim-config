---Lua: what to run and test.
---
---`lua/lang/init.lua` explains the fields and maps the keys. Each other file in
---this folder does one part of the work.
---
---Commands run from the project's folder, whatever Neovim's current directory
---is. `lua/lang/lua/interpreter.lua` finds what runs them, and explains which
---projects are supported and what they must have installed.
---@see https://lunarmodules.github.io/busted/

local errors = require("lang.lua.errors")
local target = require("lang.lua.target")

---@type user.lang.Language
return {
  name = "Lua",
  filetypes = target.filetypes,
  scopes = { cursor = "test or group under cursor", unit = "file", project = "project" },
  target = target.find,
  parse_line = errors.parse_line,
  explain = errors.explain,
  coverage = require("lang.lua.coverage"),

  ---@param file user.lua.File
  run = function(file)
    local args = vim.list_slice(file.interpreter)
    table.insert(args, file.arg)
    return args, vim.fs.basename(args[1]) .. " " .. file.arg
  end,

  ---@param file user.lua.File
  ---@param extra string[]
  test = function(file, extra)
    local script = vim.api.nvim_get_runtime_file("lua/lang/lua/run_busted.lua", false)[1]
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
    return args, "busted" .. (file.test and " " .. file.test or "")
  end,
}
