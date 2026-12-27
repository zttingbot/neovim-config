---Keys that build, run, serve, test and debug code, the same in every language.
---
---`lua/langs/init.lua` maps them, and those that only one language has, which
---are in `lua/langs/languages/`. `lua/langs/engine/actions.lua` has the
---function each one names.

---A language gets the keys whose `needs` and `scope` it has. In `desc`, its
---name and its word for the scope are filled in.
---@type user.langs.Key[]
return {
  { "<localleader>b", "build", needs = "build", scope = "unit", desc = "Build %s %s" },
  { "<localleader>B", "build", needs = "build", scope = "project", desc = "Build %s %s" },
  { "<localleader>r", "run", needs = "run", scope = "unit", desc = "Run %s %s" },
  { "<localleader>R", "run_with_arguments", needs = "run", scope = "unit", desc = "Run %s %s with arguments" },
  { "<localleader>s", "serve", needs = "servers", scope = "project", desc = "Serve %s %s" },
  { "<localleader>t", "test", needs = "test_tools", scope = "cursor", desc = "Test %s %s" },
  { "<localleader>p", "test", needs = "test_tools", scope = "unit", desc = "Test %s %s" },
  { "<localleader>m", "test", needs = "test_tools", scope = "project", desc = "Test %s %s" },
  { "<localleader>ct", "cover", needs = "coverage", scope = "cursor", desc = "Cover %s %s" },
  { "<localleader>cp", "cover", needs = "coverage", scope = "unit", desc = "Cover %s %s" },
  { "<localleader>cm", "cover", needs = "coverage", scope = "project", desc = "Cover %s %s" },
  { "<localleader>d", "debug", needs = "debug", scope = "cursor", desc = "Debug %s test under cursor" },

  { "<localleader>cc", "clear_coverage", needs = "coverage", desc = "Clear coverage" },
  -- These act on the last command of the current file's language.
  { "<localleader>l", "rerun", desc = "Rerun last command" },
  { "<localleader>o", "toggle_output", desc = "Toggle output" },
}
