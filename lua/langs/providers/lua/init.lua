---Lua: what to run, test and debug. Only debugging needs a plugin.
---
---`lua/langs/init.lua` explains the fields and maps the keys. Each other file in
---this folder does one part of the work. Those in `scripts/` aren't modules to
---load: the Lua that runs the project's code reads them, not this Neovim.
---
---Commands run from the project's folder, whatever Neovim's current directory
---is. `lua/langs/providers/lua/interpreter.lua` finds what runs them, and explains which
---projects are supported and what they must have installed.
---@see https://lunarmodules.github.io/busted/

local errors = require("langs.providers.lua.errors")
local target = require("langs.providers.lua.target")

---@type user.langs.Language
return {
  name = "Lua",
  filetypes = target.filetypes,
  scopes = { cursor = "test or group under cursor", unit = "file", project = "project" },
  target = target.find,
  parse_line = errors.parse_line,
  explain = errors.explain,
  coverage = require("langs.providers.lua.coverage"),
  debug = require("langs.providers.lua.debug").test,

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
