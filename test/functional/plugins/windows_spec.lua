---Moving between splits and resizing them.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("windows", function()
  t.before_each(config.start)

  t.it("moves in every direction", function()
    n.command("vsplit | wincmd t | split | wincmd t")
    local steps = { { "<C-j>", "j" }, { "<C-k>", "k" }, { "<C-l>", "l" }, { "<C-h>", "h" } }
    for _, step in ipairs(steps) do
      local want = n.eval(("win_getid(winnr('%s'))"):format(step[2]))
      assert(want ~= n.eval("win_getid()"), "no split to move to with " .. step[1])
      n.feed(step[1])
      t.eq(want, n.eval("win_getid()"))
    end
  end)

  t.it("resizes in every direction", function()
    n.command("vsplit | wincmd t | split | wincmd t")
    local size = "[winwidth(0), winheight(0)]"
    local before = n.eval(size)
    n.feed("<A-l><A-j>")
    local bigger = n.eval(size)
    assert(bigger[1] > before[1] and bigger[2] > before[2], "didn't grow")
    n.feed("<A-h><A-k>")
    t.eq(before, n.eval(size))
  end)
end)
