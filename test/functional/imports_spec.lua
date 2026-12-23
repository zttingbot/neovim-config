---Organizing imports with `<leader>co`.
---
---The samples are also badly formatted. Organizing imports must not fix that.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

---Wait until a server offers to organize the current buffer's imports. Being
---attached isn't enough: gopls still has to load the project.
---@param name string
local function wait_for_server(name)
  t.retry(nil, 15000, function()
    t.eq(
      true,
      n.exec_lua(function(server)
        local client = vim.lsp.get_clients({ bufnr = 0, name = server })[1]
        if not client then
          return false
        end
        local params = vim.lsp.util.make_range_params(0, client.offset_encoding)
        params.context = { only = { "source.organizeImports" }, diagnostics = {} }
        local response = client:request_sync("textDocument/codeAction", params, 5000, 0)
        return response ~= nil and #(response.result or {}) > 0
      end, name)
    )
  end)
end

t.describe("organize imports", function()
  t.before_each(config.start)

  t.it("adds missing and removes unused imports in Go, but not on save", function()
    config.need_command("go", "version")
    config.need_command("gopls", "version")
    config.open_project({
      {
        "main.go",
        [[
package main

import "strings"

func main() {
  fmt.Println( os.Args )
}]],
      },
      { "go.mod", "module example.com/test\n\ngo 1.21" },
    })
    wait_for_server("gopls")
    config.expect_save_changes_nothing()

    n.feed("<Space>co")
    config.expect_buffer([[
package main

import (
	"fmt"
	"os"
)

func main() {
  fmt.Println( os.Args )
}]])
  end)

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
    wait_for_server("ruff")
    config.expect_save_changes_nothing()

    n.feed("<Space>co")
    config.expect_buffer([[
from collections import OrderedDict
import os
import sys

x = { "a":1 }]])
  end)
end)
