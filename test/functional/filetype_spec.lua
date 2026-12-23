---Filetype settings this config adds or could break.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("filetype", function()
  t.before_each(config.start)

  t.it("uses tabs and // comments in go.work", function()
    config.open_project({ { "go.work", "go 1.24" } })
    t.eq("gowork", n.eval("&filetype"))
    t.eq(0, n.eval("&expandtab"))
    n.feed("gcc")
    config.expect_buffer("// go 1.24")
  end)

  for _, filetype in ipairs({ "gomod", "gowork" }) do
    t.it("keeps the indent on a new line in " .. filetype, function()
      config.type(filetype, "use (<CR><Tab>./a<CR>./b")
      config.expect_buffer("use (\n\t./a\n\t./b\n)")
    end)
  end
end)
