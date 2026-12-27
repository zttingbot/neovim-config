---Lua: what its keys run. `lua/langs/types.lua` explains every field.

local lua = require("langs.adapters.lua")

---@type user.langs.Language
return {
  name = "Lua",
  filetypes = { "lua" },
  scopes = { cursor = "test or group under cursor", unit = "file", project = "project" },

  run = lua.run,
  debug = lua.debug,

  test_tools = { lua.neovim, lua.busted },

  -- How the adapter reads code and output.
  parser = "lua",
  target = lua.target,
  parse_line = lua.parse_line,
  explain = lua.explain,
}
