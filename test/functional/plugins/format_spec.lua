---Formatting with `<leader>cf`. Each language's folder tests its formatter.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("format", function()
  t.before_each(config.start)

  t.it("changes the whole buffer", function()
    config.need_command("shfmt", "--version")
    config.open_project({ { "a.sh", "if a;then\nb\nfi\nc   d" }, { ".editorconfig", "root = true" } })
    n.feed("<Space>cf")
    config.expect_buffer("if a; then\n\tb\nfi\nc d")
  end)
end)
