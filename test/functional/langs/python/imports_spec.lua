---Organizing Python imports with `<leader>co`.
---
---The sample is also badly formatted. Organizing imports must not fix that.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

t.describe("Python imports", function()
  t.before_each(config.start)

  t.it("sorts imports as the project says in Python, but not on save", function()
    config.need_command("ruff", "--version")
    config.open_project({
      {
        "main.py",
        [[
import sys
from collections import OrderedDict
import os

x = { "a":1 }]],
      },
      { "pyproject.toml", "[tool.ruff.lint.isort]\nforce-sort-within-sections = true" },
    })
    lang.wait_for_import_server("ruff")
    config.expect_save_changes_nothing()

    n.feed("<Space>co")
    config.expect_buffer([[
from collections import OrderedDict
import os
import sys

x = { "a":1 }]])
  end)
end)
