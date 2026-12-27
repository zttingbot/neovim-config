---Testing Go with `go test`, and the coverage it measures.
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
local marked_lines = lang.marked_lines

---@return integer[]
local function uncovered_lines()
  return marked_lines(false)
end

t.describe("Go test commands", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("go", "version")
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

  t.it("test a package for data races", function()
    config.need_command("cc", "--version")
    local dir = config.open_project({
      {
        "a/a_test.go",
        [[
package a

import "testing"

func TestRace(t *testing.T) {
	x, done := 0, make(chan bool)
	go func() {
		x++
		done <- true
	}()
	x++
	<-done
}]],
      },
      { "b/b_test.go", 'package b\n\nimport "testing"\n\nfunc TestB(t *testing.T) {\n\tt.Error("broken")\n}' },
      GO_MOD,
    })
    n.feed([[\m]])
    expect_quickfix(dir, { "b/b_test.go:6" })
    n.feed([[\P]])
    -- Both accesses, then where the goroutine started.
    t.retry(nil, 30000, function()
      local lines = n.exec_lua(function()
        return vim.tbl_map(function(item)
          return ("%s:%d"):format(vim.fs.basename(vim.api.nvim_buf_get_name(item.bufnr)), item.lnum)
        end, vim.fn.getqflist())
      end)
      table.sort(lines)
      t.eq({ "a_test.go:11", "a_test.go:7", "a_test.go:8" }, lines)
    end)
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
    n.feed([[\cp]])
    t.retry(nil, 30000, function()
      local lines = uncovered_lines()
      -- Go versions differ on whether the closing brace on line 7 counts.
      t.eq({ 5, 6, #lines == 3 and 7 or nil }, lines)
    end)
    n.feed([[\cc]])
    t.eq({}, uncovered_lines())
    t.eq({}, marked_lines(true))
  end)

  t.it("mark covered lines, but not blank lines or comments", function()
    config.open_project({
      { "a.go", "package a\n\n// A adds.\nfunc A() int {\n\tx := 1\n\n\t// Why.\n\tx++\n\treturn x\n}" },
      { "a_test.go", 'package a\n\nimport "testing"\n\nfunc TestA(t *testing.T) { A() }' },
      GO_MOD,
    })
    n.feed([[\cp]])
    t.retry(nil, 30000, function()
      local lines = marked_lines(true)
      -- Go versions differ on whether the function's own lines count.
      local body = vim.tbl_filter(function(lnum)
        return lnum > 4 and lnum < 10
      end, lines)
      t.eq({ 5, 8, 9 }, body)
    end)
    t.eq({}, uncovered_lines())
  end)

  t.it("cover only the test under the cursor", function()
    config.need_parsers("go")
    local dir = config.open_project({
      {
        "a_test.go",
        'package a\n\nimport "testing"\n\nfunc TestOne(t *testing.T) { One() }\n\nfunc TestTwo(t *testing.T) { Two() }',
      },
      { "a.go", "package a\n\nfunc One() int {\n\treturn 1\n}\n\nfunc Two() int {\n\treturn 2\n}" },
      GO_MOD,
    })
    n.feed([[5G\ct]])
    n.command("edit " .. dir .. "/a.go")
    t.retry(nil, 30000, function()
      assert(vim.list_contains(marked_lines(true), 4), "One isn't covered")
      assert(vim.list_contains(uncovered_lines(), 8), "Two isn't uncovered")
    end)
  end)

  t.it("cover a module, but not others in the workspace", function()
    local files = { { "go.work", "go 1.21\n\nuse (\n\t./app\n\t./other\n)" } }
    for _, module in ipairs({ "app", "other" }) do
      table.insert(files, { module .. "/go.mod", ("module example.com/%s\n\ngo 1.21"):format(module) })
      -- The same file name in two packages, and different lines covered.
      for _, pkg in ipairs({ "a", "b" }) do
        local call = pkg == "a" and "F(true)" or "F(false)"
        vim.list_extend(files, {
          {
            ("%s/%s/f.go"):format(module, pkg),
            ("package %s\n\nfunc F(x bool) int {\n\tif x {\n\t\treturn 1\n\t}\n\treturn 2\n}"):format(pkg),
          },
          {
            ("%s/%s/f_test.go"):format(module, pkg),
            ('package %s\n\nimport "testing"\n\nfunc TestF(t *testing.T) { %s }'):format(pkg, call),
          },
        })
      end
    end
    local dir = config.open_project(files)
    n.command("edit " .. dir .. "/app/b/f.go")
    n.feed([[\cm]])
    t.retry(nil, 30000, function()
      assert(vim.list_contains(uncovered_lines(), 5), "no marks in b")
      assert(vim.list_contains(marked_lines(true), 7), "no covered lines in b")
    end)
    n.command("edit " .. dir .. "/app/a/f.go")
    assert(vim.list_contains(marked_lines(true), 5), "no covered lines in a")
    assert(vim.list_contains(uncovered_lines(), 7), "no marks in a")
    n.command("edit " .. dir .. "/other/a/f.go")
    t.eq({}, marked_lines(true))
    t.eq({}, uncovered_lines())
  end)
end)
