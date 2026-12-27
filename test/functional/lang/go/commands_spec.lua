---Go commands: build, run and rerun.
---
---Neovim's current directory is never in the project, so these also check that
---a command finds the package and module of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

local GO_MOD = { "go.mod", "module example.com/app\n\ngo 1.21" }

local expect_output = lang.expect_output
local expect_quickfix = lang.expect_quickfix
local output = lang.output

t.describe("Go commands", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("go", "version")
  end)

  t.it("build a package without leaving a binary", function()
    local dir = config.open_project({
      { "cmd/hello/main.go", "package main\n\nfunc main() {\n\tnope()\n}" },
      GO_MOD,
    })
    n.feed([[\b]])
    expect_quickfix(dir, { "cmd/hello/main.go:4" })

    -- Passes only if the change was saved.
    n.command("%s/nope/println/")
    n.feed([[\b]])
    expect_quickfix(dir, {})
    t.eq({ "cmd", "go.mod" }, n.fn.readdir(dir))
    t.eq({ "main.go" }, n.fn.readdir(dir .. "/cmd/hello"))
  end)

  t.it("build every package in the module, but not in others", function()
    local dir = config.open_project({
      { "app/main.go", "package main\n\nfunc main() {}" },
      { "app/go.mod", GO_MOD[2] },
      { "app/user/user.go", "package user\n\nvar X int = nope" },
      { "other/go.mod", "module example.com/other\n\ngo 1.21" },
      { "other/other.go", "package other\n\nvar X int = nope" },
    })
    n.feed([[\B]])
    expect_quickfix(dir, { "app/user/user.go:3" })
  end)

  t.it("run a package with arguments, and rerun it from another package", function()
    local dir = config.open_project({
      {
        "main.go",
        [[
package main

import "os"

func main() {
	println("first", len(os.Args), os.Args[1])
}]],
      },
      { "user/user.go", "package user" },
      GO_MOD,
    })
    n.feed([[\R'two words'<CR>]])
    expect_output("first 2 two words")

    n.command("%s/first/second/")
    n.command("edit " .. dir .. "/user/user.go")
    n.feed([[\l]])
    expect_output("second 2 two words")
  end)

  t.it("restart a running program, and hide its output", function()
    config.open_project({
      {
        "main.go",
        [[
package main

import (
	"net"
	"time"
)

func main() {
	// Fails while the previous program still holds the port.
	if _, err := net.Listen("tcp", "127.0.0.1:47613"); err != nil {
		panic(err)
	}
	println("listening")
	time.Sleep(time.Minute)
}]],
      },
      GO_MOD,
    })
    n.feed([[\r]])
    expect_output("listening")
    local old = n.exec_lua("return vim.fn.bufnr('^term://')")
    n.feed([[\l]])
    -- The old program printed the same text, so wait until its output closes.
    t.retry(nil, 30000, function()
      t.eq(false, n.exec_lua("return vim.api.nvim_buf_is_valid(...)", old))
    end)
    expect_output("listening")

    n.feed([[\o]])
    t.eq(nil, output())
    n.feed([[\o]])
    expect_output("listening")
  end)

  t.it("list where a panic came from, across a go.work workspace", function()
    local dir = config.open_project({
      {
        "app/main.go",
        [[
package main

import "example.com/other"

func main() {
	println(other.Read(nil))
}]],
      },
      { "app/go.mod", GO_MOD[2] },
      { "other/go.mod", "module example.com/other\n\ngo 1.21" },
      -- Short enough for Go to inline, which changes its line in the trace.
      { "other/other.go", "package other\n\nfunc Read(p *int) int { return *p }" },
      { "go.work", "go 1.21\n\nuse (\n\t./app\n\t./other\n)" },
    })
    n.feed([[\r]])
    expect_quickfix(dir, { "other/other.go:3", "app/main.go:6" })
  end)

  t.it("remove their keys when the filetype changes", function()
    config.open_project({ { "main.go", "package main" }, GO_MOD })
    local function go_keys()
      return n.exec_lua(function()
        local keys = {}
        for _, map in ipairs(vim.api.nvim_buf_get_keymap(0, "n")) do
          if vim.startswith(map.lhs, "\\") then
            table.insert(keys, map.lhs)
          end
        end
        return keys
      end)
    end
    assert(#go_keys() > 0, "no keys")
    n.command("set filetype=text")
    t.eq({}, go_keys())
    config.expect_no_errors()
    n.command("set filetype=go")
    assert(#go_keys() > 0, "no keys after switching back")
  end)
end)
