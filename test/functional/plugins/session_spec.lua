---Saving and restoring sessions.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("session", function()
  t.before_each(config.start)

  t.it("restores the files of this directory, or the last ones", function()
    local dir = config.open_project({ { "a.txt", "a" }, { "b.txt", "b" } })
    n.command("cd " .. dir)
    n.command("split " .. dir .. "/b.txt")
    n.exec_lua(function()
      local persistence = require("persistence")
      persistence.save()
      -- Sessions are sorted by whole seconds, and the previous test may have
      -- saved its own in this one.
      local later = os.time() + 10
      vim.uv.fs_utime(persistence.current(), later, later)
    end)
    for _, keys in ipairs({ "<Space>qs", "<Space>ql" }) do
      n.command("only | enew | bufdo bwipeout")
      t.eq("", n.api.nvim_buf_get_name(0))
      n.feed(keys)
      t.retry(nil, 5000, function()
        t.eq(dir .. "/b.txt", n.api.nvim_buf_get_name(0))
      end)
      t.eq(2, n.fn.winnr("$"))
    end
  end)

  t.it("stops saving on exit", function()
    config.open_project({ { "a.txt", "a" } })
    local active = "return require('persistence').active()"
    t.eq(true, n.exec_lua(active))
    n.feed("<Space>qd")
    t.eq(false, n.exec_lua(active))
  end)

  t.it("selects a session from a list", function()
    local dir = config.open_project({ { "a.txt", "a" } })
    n.command("cd " .. dir)
    n.exec_lua(function()
      require("persistence").save()
      vim.ui.select = function(items)
        _G.offered = #items
      end
    end)
    n.feed("<Space>qS")
    assert(n.exec_lua("return _G.offered") > 0, "nothing offered")
  end)
end)
