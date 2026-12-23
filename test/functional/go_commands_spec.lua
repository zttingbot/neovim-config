---Go commands: build, run, test, rerun and coverage.
---
---Neovim's current directory is never in the project, so these also check that
---a command finds the package and module of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

local GO_MOD = { "go.mod", "module example.com/app\n\ngo 1.21" }

---Text of the terminal split, or nothing when it is hidden. Joined into one
---line, because the terminal breaks long ones.
---@return string?
local function output()
  return n.exec_lua(function()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].buftype == "terminal" then
        return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false))
      end
    end
  end)
end

---@param text string
local function expect_output(text)
  t.retry(nil, 30000, function()
    local got = output() or "(hidden)"
    assert(got:find(text, 1, true), ("no %q in: %s"):format(text, got))
  end)
end

---Wait for the quickfix list to hold these places.
---@param dir string the project
---@param want string[] as `<path in the project>:<line>`
local function expect_quickfix(dir, want)
  t.retry(nil, 30000, function()
    local got = n.exec_lua(function(root)
      return vim.tbl_map(function(item)
        return ("%s:%d"):format(vim.fs.relpath(root, vim.api.nvim_buf_get_name(item.bufnr)), item.lnum)
      end, vim.fn.getqflist())
    end, dir)
    t.eq(want, got)
  end)
end

---@return integer[] lines marked as uncovered in the current buffer
local function uncovered_lines()
  return n.exec_lua(function()
    local ns = vim.api.nvim_create_namespace("user_go_coverage")
    return vim.tbl_map(function(mark)
      return mark[2] + 1
    end, vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}))
  end)
end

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
    n.feed([[\l]])
    expect_output("listening")

    n.feed([[\o]])
    t.eq(nil, output())
    n.feed([[\o]])
    expect_output("listening")
  end)

  t.it("stay responsive while a program that ignores signals stops", function()
    config.open_project({ { "main.go", "package main" }, GO_MOD })
    local elapsed = n.exec_lua(function()
      local run = require("lang.go.output").run
      local ignore = "trap '' HUP TERM; echo ready; while :; do sleep 0.1; done"
      run({ "sh", "-c", ignore }, "/", function()
        _G.replaced_exited = true
      end)
      vim.wait(5000, function()
        return vim.iter(vim.api.nvim_list_bufs()):any(function(buf)
          return vim.list_contains(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "ready")
        end)
      end)
      local before = vim.uv.hrtime()
      run({ "echo", "skipped" }, "/", function()
        _G.replaced_exited = true
      end)
      run({ "echo", "replacement" }, "/", function() end)
      return (vim.uv.hrtime() - before) / 1e6
    end)
    assert(elapsed < 500, ("blocked for %d ms"):format(elapsed))
    expect_output("replacement")
    t.eq(vim.NIL, n.exec_lua("return _G.replaced_exited or vim.NIL"))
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

  t.it("test a package or the module", function()
    local dir = config.open_project({
      {
        "a/a_test.go",
        'package a\n\nimport "testing"\n\nfunc TestA(t *testing.T) {\n\tt.Error("broken")\n}',
      },
      -- Go's own code is in the trace too, but not in the list.
      {
        "b/b_test.go",
        'package b\n\nimport "testing"\n\nfunc TestB(t *testing.T) {\n\tpanic("broken")\n}',
      },
      GO_MOD,
    })
    n.feed([[\p]])
    expect_quickfix(dir, { "a/a_test.go:6" })
    n.feed([[\m]])
    expect_quickfix(dir, { "a/a_test.go:6", "b/b_test.go:6" })
  end)

  t.it("test only the function under the cursor", function()
    config.need_parsers("go")
    config.open_project({
      {
        "a_test.go",
        [[
package a

import "testing"

func TestOne(t *testing.T) {
	t.Log("one")
}

func TestOneMore(t *testing.T) {
	t.Error("broken")
}]],
      },
      GO_MOD,
    })
    n.feed([[6G\t]])
    expect_output("--- PASS: TestOne ")
    -- Go's summary, which would say FAIL if the other test ran too.
    expect_output("PASSok")
  end)

  t.it("test only the subtest under the cursor", function()
    config.need_parsers("go")
    config.open_project({
      {
        "a_test.go",
        [[
package a

import "testing"

func TestParent(t *testing.T) {
	t.Run("one (a/b)", func(t *testing.T) {
		t.Run("inner", func(t *testing.T) {
			t.Log("inner")
		})
		t.Run("broken", func(t *testing.T) {
			t.Error("broken")
		})
	})
	t.Run("two", func(t *testing.T) {
		t.Error("broken")
	})
	for _, name := range []string{"x", "y"} {
		t.Run(name, func(t *testing.T) {
			t.Run("in table", func(t *testing.T) {})
		})
	}
}]],
      },
      GO_MOD,
    })
    -- In the indent, on the line that starts the subtest.
    n.feed([[7G0\t]])
    expect_output("--- PASS: TestParent/one_(a/b)/inner ")
    expect_output("PASSok")

    -- These names are only known at run time, so the whole test runs.
    n.feed([[19G\t]])
    expect_output("--- FAIL: TestParent/two ")
  end)

  t.it("test a subtest whose name has escapes", function()
    config.need_parsers("go")
    config.open_project({
      {
        "a_test.go",
        [[
package a

import "testing"

func TestParent(t *testing.T) {
	t.Run("case\x2eone \"\\\101\u00e9\U0001F600\t\a\x01", func(t *testing.T) {})
	t.Run(`raw\x2e`, func(t *testing.T) {})
	t.Run("broken", func(t *testing.T) {
		t.Error("broken")
	})
}]],
      },
      GO_MOD,
    })
    n.feed([[6G\t]])
    expect_output([[--- PASS: TestParent/case.one_"\Aé😀_\a\x01 ]])
    expect_output("PASSok")
    n.feed([[7G\t]])
    expect_output([[--- PASS: TestParent/raw\x2e ]])
    expect_output("PASSok")
  end)

  t.it("mark uncovered lines until cleared, also when a test fails", function()
    config.open_project({
      {
        "sign.go",
        [[
package sign

func Sign(x int) int {
	if x < 0 {
		x = 0
		return -1
	}
	return 1
}]],
      },
      {
        "sign_test.go",
        'package sign\n\nimport "testing"\n\nfunc TestSign(t *testing.T) {\n\tt.Error(Sign(1))\n}',
      },
      GO_MOD,
    })
    n.feed([[\c]])
    t.retry(nil, 30000, function()
      local lines = uncovered_lines()
      -- Go versions differ on whether the closing brace on line 7 counts.
      t.eq({ 5, 6, #lines == 3 and 7 or nil }, lines)
    end)
    n.feed([[\C]])
    t.eq({}, uncovered_lines())
  end)

  t.it("remove a file's coverage marks when it changes", function()
    config.open_project({
      { "a.go", "package a\n\nfunc A() int {\n\treturn 1\n}" },
      { "a_test.go", 'package a\n\nimport "testing"\n\nfunc TestA(t *testing.T) {}' },
      GO_MOD,
    })
    n.feed([[\c]])
    t.retry(nil, 30000, function()
      assert(#uncovered_lines() > 0, "no marks")
    end)
    n.feed("4Gddkoreturn 2<Esc>")
    t.eq({}, uncovered_lines())
    n.command("write")
    n.command("edit")
    t.eq({}, uncovered_lines())

    n.feed([[\c]])
    t.retry(nil, 30000, function()
      assert(#uncovered_lines() > 0, "no marks after measuring again")
    end)
  end)

  t.it("remove a file's coverage marks when it is reloaded", function()
    local dir = config.open_project({
      { "a.go", "package a\n\nfunc A() int {\n\treturn 1\n}" },
      { "a_test.go", 'package a\n\nimport "testing"\n\nfunc TestA(t *testing.T) {}' },
      GO_MOD,
    })
    for _, reload in ipairs({ "checktime", "edit" }) do
      n.feed([[\c]])
      t.retry(nil, 30000, function()
        assert(#uncovered_lines() > 0, "no marks before " .. reload)
      end)
      local path = dir .. "/a.go"
      vim.fn.writefile({ "package a", "", "// " .. reload, "func A() int {", "\treturn 1", "}" }, path)
      -- An old time, so only the reload can tell that the file changed.
      assert(vim.uv.fs_utime(path, 1000, 1000))
      n.command("set autoread | " .. reload)
      t.eq("// " .. reload, n.fn.getline(3))
      t.eq({}, uncovered_lines())
    end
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
    n.command("set filetype=python")
    t.eq({}, go_keys())
    config.expect_no_errors()
    n.command("set filetype=go")
    assert(#go_keys() > 0, "no keys after switching back")
  end)
end)
