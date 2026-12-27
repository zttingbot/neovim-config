---Runs in the project's Lua, not in this Neovim.
---
---Settings for LuaCov, which reads this file itself.
---
---busted takes LuaCov's settings only from a file, and this one replaces the
---project's `.luacov`, so it loads that first.
---`lua/langs/adapters/lua/test/busted.lua` says where the report goes and reads
---it.
---@see https://lunarmodules.github.io/luacov/

local config = setmetatable({}, { __index = _G })
local ok, result, message = require("luacov.util").load_config(".luacov", config)
-- Most projects have none, which is a "read" error.
if not ok and result ~= "read" then
  error(".luacov: " .. message, 0)
end
setmetatable(config, nil)
-- It may set globals or return a table. LuaCov prefers the globals too.
for key, value in pairs(ok and type(result) == "table" and result or {}) do
  if config[key] == nil then
    config[key] = value
  end
end

config.exclude = config.exclude or {}
-- Otherwise LuaCov also measures busted, other packages and our own script.
table.insert(config.exclude, "/share/lua/5%.%d/")
table.insert(config.exclude, "/langs/adapters/lua/scripts/run_busted$")

config.statsfile = os.getenv("NVIM_LUACOV_STATS")
config.reportfile = os.getenv("NVIM_LUACOV_REPORT")
config.runreport = true
config.reporter = "nvim"

-- LuaCov's data file only counts hits, so it doesn't tell a missed line from a
-- comment. Its reporters do, but the included ones write for people to read.
package.preload["luacov.reporter.nvim"] = function()
  local reporter = require("luacov.reporter")
  local line_reporter = setmetatable({}, reporter.ReporterBase)
  line_reporter.__index = line_reporter

  function line_reporter:on_hit_line(file, lnum)
    self:write(lnum, ":1:", file, "\n")
  end

  function line_reporter:on_mis_line(file, lnum)
    self:write(lnum, ":0:", file, "\n")
  end

  return {
    report = function()
      reporter.report(line_reporter)
    end,
  }
end

return config
