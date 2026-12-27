---Keys that need a language server.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("LSP keys", function()
  t.before_each(config.start)

  t.it("are missing in a buffer without a language server", function()
    t.eq("", n.fn.maparg("<leader>co", "n"))
  end)
end)
