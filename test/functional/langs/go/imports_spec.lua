---Organizing Go imports with `<leader>co`.
---
---The sample is also badly formatted. Organizing imports must not fix that.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

t.describe("Go imports", function()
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
    lang.wait_for_import_server("gopls")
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
end)
