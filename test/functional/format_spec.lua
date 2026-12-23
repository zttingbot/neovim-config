---Formatting with `<leader>cf`.
---
---The samples also have missing, unused or unsorted imports. Formatting must
---not fix those.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("format", function()
  t.before_each(config.start)

  t.it("changes a selection or the whole buffer in Go, but not on save", function()
    config.need_command("go", "version")
    config.open_project({
      {
        "main.go",
        [[
package main

import "strings"

func a() {
  x:=1
}

func main() {
  fmt.Println( os.Args )
}]],
      },
      { "go.mod", "module example.com/test\n\ngo 1.21" },
    })
    config.expect_save_changes_nothing()

    n.feed("10GV<Space>cf")
    config.expect_buffer([[
package main

import "strings"

func a() {
  x:=1
}

func main() {
	fmt.Println(os.Args)
}]])

    n.feed("<Esc><Space>cf")
    config.expect_buffer([[
package main

import "strings"

func a() {
	x := 1
}

func main() {
	fmt.Println(os.Args)
}]])
  end)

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
