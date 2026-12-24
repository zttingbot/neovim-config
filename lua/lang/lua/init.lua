---Lua: what to run, test and debug. Only debugging needs a plugin.
---
---`lua/lang/init.lua` explains the fields and maps the keys. Each other file in
---this folder does one part of the work. Those in `scripts/` aren't modules to
---load: the Lua that runs the project's code reads them, not this Neovim.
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
  debug = require("lang.lua.debug").test,

  ---@param file user.lua.File
  run = function(file)
    local args = target.run_command(file)
    return args, vim.fs.basename(args[1]) .. " " .. file.arg
  end,

  ---@param file user.lua.File
  ---@param extra string[]
  test = function(file, extra)
    return target.test_command(file, extra), "busted" .. (file.test and " " .. file.test or "")
  end,
}
