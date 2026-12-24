---Indenting Lua while typing.

local t = require("test.testutil")
local config = require("test.helpers")

t.describe("Lua indent", function()
  t.before_each(config.start)

  -- Lua has no treesitter indent rules, so it must keep Neovim's own indent.
  t.it("indents typed Lua", function()
    config.type("lua", "function f()<CR>if a then<CR>b()")
    config.expect_buffer("function f()\n  if a then\n    b()")
  end)
end)
