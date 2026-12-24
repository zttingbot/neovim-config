---Keys that build, run, test and debug code, the same in every language.
---
---`lua/lang/init.lua` maps them, and those that only one language has, which are
---in `lua/lang/<language>/init.lua`.

local actions = require("lang.actions")
local command = require("lang.runner.command")
local coverage = require("lang.runner.coverage")
local output = require("lang.runner.output")

---A language gets the keys whose `needs` and `scope` it has. In `desc`, its name
---and its word for the scope are filled in.
---@type user.lang.Key[]
return {
  { "<localleader>b", actions.build, needs = "build", scope = "unit", desc = "Build %s %s" },
  { "<localleader>B", actions.build, needs = "build", scope = "project", desc = "Build %s %s" },
  { "<localleader>r", actions.run, needs = "run", scope = "unit", desc = "Run %s %s" },
  { "<localleader>R", actions.run_with_arguments, needs = "run", scope = "unit", desc = "Run %s %s with arguments" },
  { "<localleader>t", actions.test, needs = "test", scope = "cursor", desc = "Test %s %s" },
  { "<localleader>p", actions.test, needs = "test", scope = "unit", desc = "Test %s %s" },
  { "<localleader>m", actions.test, needs = "test", scope = "project", desc = "Test %s %s" },
  { "<localleader>ct", actions.cover, needs = "coverage", scope = "cursor", desc = "Cover %s %s" },
  { "<localleader>cp", actions.cover, needs = "coverage", scope = "unit", desc = "Cover %s %s" },
  { "<localleader>cm", actions.cover, needs = "coverage", scope = "project", desc = "Cover %s %s" },
  { "<localleader>d", actions.debug, needs = "debug", scope = "cursor", desc = "Debug %s test under cursor" },

  { "<localleader>cc", coverage.clear, desc = "Clear coverage" },
  -- These act on the last command of the current file's language.
  { "<localleader>l", command.rerun, desc = "Rerun last command" },
  { "<localleader>o", output.toggle, desc = "Toggle output" },
}
