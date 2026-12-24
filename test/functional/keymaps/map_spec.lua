---`map()`, for the keys that no plugin maps itself.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("map", function()
  t.before_each(config.start)

  t.it("passes on every option, and only maps the given buffer", function()
    n.exec_lua(function()
      require("keymaps").map({
        { "<F2>", "'ix'", mode = { "n", "x" }, expr = true, nowait = true, desc = "Probe" },
      }, 0)
    end)
    for _, mode in ipairs({ "n", "x" }) do
      local map = n.fn.maparg("<F2>", mode, false, true)
      t.eq({ 1, 1, 1, "Probe" }, { map.buffer, map.expr, map.nowait, map.desc })
    end
    n.command("enew")
    t.eq("", n.fn.maparg("<F2>", "n"))
  end)

  t.it("rejects an unknown option", function()
    local ok = n.exec_lua(function()
      return (pcall(require("keymaps").map, { { "<F2>", "x", despc = "Typo" } }))
    end)
    t.eq(false, ok)
  end)
end)
