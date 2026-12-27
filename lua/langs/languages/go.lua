---Go: what its keys run. `lua/langs/types.lua` explains every field.

local go = require("langs.adapters.go")

---@type user.langs.Language
return {
  name = "Go",
  filetypes = { "go", "gomod", "gowork" },
  scopes = { cursor = "function under cursor", unit = "package", project = "module" },

  build = go.build,
  run = go.run,
  debug = go.debug,

  test_tools = { go.test },

  keys = {
    -- Needs a C compiler.
    { "<localleader>P", go.test_for_races, scope = "unit", desc = "Test %s %s for data races" },
  },

  -- How the adapter reads code and output.
  parser = "go",
  target = go.target,
  parse_line = go.parse_line,
}
