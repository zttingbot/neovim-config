---Debugging Go with Delve: packages, single tests and reruns.
---
---Neovim's current directory is never in the project, so these also check that
---Delve finds the module of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

local GO_MOD = { "go.mod", "module example.com/app\n\ngo 1.21" }

---Wait until the program is paused at this place.
---@param want string as `<file name>:<line>`
local function expect_stopped(want)
  t.retry(nil, 40000, function()
    local got = n.exec_lua(function()
      local session = require("dap").session()
      local frame = session and session.stopped_thread_id and session.current_frame
      return frame and ("%s:%d"):format(vim.fs.basename(frame.source.path), frame.line) or "(not stopped)"
    end)
    t.eq(want, got)
  end)
end

local function expect_ended()
  t.retry(nil, 40000, function()
    t.eq(true, n.exec_lua("return require('dap').session() == nil"))
  end)
end

---Text of the debug console, or nothing when it is hidden.
---@return string?
local function console()
  return n.exec_lua(function()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].filetype == "dap-repl" then
        return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
      end
    end
  end)
end

---@param text string
local function expect_console(text)
  t.retry(nil, 40000, function()
    local got = console() or "(hidden)"
    assert(got:find(text, 1, true), ("no %q in: %s"):format(text, got))
  end)
end

t.describe("Go debugging", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("go", "version")
    config.need_command("dlv", "version")
  end)

  t.it("debugs a package with several files, after saving", function()
    local dir = config.open_project({
      { "cmd/hello/main.go", "package main\n\nfunc main() {\n\tgreet()\n}" },
      { "cmd/hello/greet.go", 'package main\n\nfunc greet() {\n\tprintln("old")\n}' },
      GO_MOD,
    })
    n.command("edit " .. dir .. "/cmd/hello/greet.go")
    n.command("%s/old/new/")
    n.feed("4G db dc")
    expect_stopped("greet.go:4")
    t.eq({ "cmd", "go.mod" }, n.fn.readdir(dir))

    n.feed(" dc")
    expect_console("new")
    expect_ended()
    t.eq({ "cmd", "go.mod" }, n.fn.readdir(dir))
    config.expect_no_errors()
  end)

  t.it("debugs the package's tests from a test file, in its folder", function()
    config.open_project({
      {
        "a/a_test.go",
        [[
package a

import (
	"os"
	"testing"
)

func TestA(t *testing.T) {
	if _, err := os.Stat("a_test.go"); err != nil {
		t.Fatal(err)
	}
	println("found")
}]],
      },
      GO_MOD,
    })
    n.feed(" dc")
    expect_console("found")
    expect_ended()
  end)

  t.it("shows build errors in the console", function()
    config.open_project({ { "main.go", "package main\n\nfunc main() {\n\tnope()\n}" }, GO_MOD })
    n.feed(" dc")
    expect_console("undefined: nope")
  end)

  t.it("debugs only the test under the cursor, and reruns it from another file", function()
    config.need_parsers("go")
    local dir = config.open_project({
      {
        "a_test.go",
        [[
package a

import "testing"

func TestParent(t *testing.T) {
	t.Run("one", func(t *testing.T) {
		t.Log("one")
	})
	t.Run("two (a)", func(t *testing.T) {
		t.Log("two")
	})
}

func BenchmarkLoop(b *testing.B) {
	b.Log("bench")
}]],
      },
      { "b/b.go", "package b" },
      GO_MOD,
    })
    n.feed([[7G db10G db15G db]])
    n.feed([[10G\d]])
    expect_stopped("a_test.go:10")
    n.feed(" dc")
    expect_console("--- PASS: TestParent/two_(a)")
    expect_ended()

    n.command("edit " .. dir .. "/b/b.go")
    n.feed(" dl")
    expect_stopped("a_test.go:10")
    n.feed(" dt")
    expect_ended()

    n.command("edit " .. dir .. "/a_test.go")
    n.feed([[15G\d]])
    expect_stopped("a_test.go:15")
  end)

  t.it("replaces a paused session with a test in another package", function()
    config.need_parsers("go")
    local dir = config.open_project({
      { "a/a_test.go", 'package a\n\nimport "testing"\n\nfunc TestA(t *testing.T) {\n\tt.Log("a")\n}' },
      { "b/b_test.go", 'package b\n\nimport "testing"\n\nfunc TestB(t *testing.T) {\n\tt.Log("old")\n}' },
      GO_MOD,
    })
    n.feed([[6G db\d]])
    expect_stopped("a_test.go:6")

    n.command("edit " .. dir .. "/b/b_test.go")
    n.command("%s/old/new/")
    n.feed([[6G db\d]])
    expect_stopped("b_test.go:6")
    n.feed(" dc")
    expect_console("new")
    expect_ended()
  end)
end)
