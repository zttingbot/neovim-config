---Formatting Python with `<leader>cf`.
---
---The sample also has unused and unsorted imports. Formatting must not fix
---those.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("Python format", function()
  t.before_each(config.start)

  t.it("changes the buffer in Python, but not on save", function()
    config.need_command("ruff", "--version")
    config.open_project({
      {
        "main.py",
        [[
import sys
import os

x = { "a":1 }]],
      },
      -- Keeps Ruff from using settings outside the project.
      { "pyproject.toml", "[tool.ruff]" },
    })
    config.expect_save_changes_nothing()

    n.feed("<Space>cf")
    config.expect_buffer([[
import sys
import os

x = {"a": 1}]])
  end)
end)
