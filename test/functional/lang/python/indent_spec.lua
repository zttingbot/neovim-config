---Indenting Python while typing.

local t = require("test.testutil")
local config = require("test.helpers")

t.describe("Python indent", function()
  t.before_each(config.start)

  t.it("indents typed Python", function()
    config.need_parsers("python")
    config.type("python", "def f():<CR>if a:<CR>b()")
    config.expect_buffer("def f():\n    if a:\n        b()")
  end)
end)
