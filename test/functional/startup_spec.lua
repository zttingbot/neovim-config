---Startup: Neovim and every plugin load without reporting an error.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("startup", function()
  t.before_each(config.start)

  t.it("reports no errors", config.expect_no_errors)

  t.it("loads every plugin without errors", function()
    n.exec_lua(function()
      -- Loading the real one would install missing tools.
      package.loaded["mason-tool-installer"] = {
        setup = function() end,
        run_on_start = function() end,
      }
      require("lazy").load({ plugins = vim.tbl_keys(require("lazy.core.config").plugins) })
      -- Let callbacks the plugins scheduled run; they may report errors too.
      vim.wait(500)
    end)
    config.expect_no_errors()
  end)
end)
