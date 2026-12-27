---Formatting Lua with `<leader>cf`.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("Lua format", function()
  t.before_each(config.start)

  t.it("changes the buffer as the project says", function()
    config.need_command("stylua", "--version")
    config.open_project({ { "a.lua", "local  x = 'a'" }, { "stylua.toml", 'quote_style = "ForceSingle"' } })
    n.feed("<Space>cf")
    config.expect_buffer("local x = 'a'")
  end)
end)
