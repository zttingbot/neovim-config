---Testing Lua with Neovim's own test framework, which `make test` runs.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

local expect_output = lang.expect_output

t.describe("Lua `make test` commands", function()
  t.before_each(config.start)

  t.it("test with `make test` in a project that uses Neovim's framework", function()
    config.need_command("make", "--version")
    config.open_project({
      {
        "test/a_spec.lua",
        [==[
t.describe("group", function()
  t.it("costs $5 or `\"all\"` (100%)", function()
    print("a")
  end)

  t.it("is free", function() end)
end)]==],
      },
      {
        "Makefile",
        [[
NVIM_TEST_VERSION ?= master
.PHONY: test
test:
	@printf '<%s>' "$(TEST_FILE)" "$(TEST_FILTER)"]],
      },
      -- Nearer, but the Makefile wins.
      { "test/.busted", "return {}" },
    })
    -- The `make test` that runs this passes its own options down in these.
    n.command("unlet $MAKEFLAGS $TEST_FILE $TEST_FILTER")
    n.feed([[3G\t]])
    local name = 'group costs $5 or `"all"` (100%)'
    expect_output("<test/a_spec.lua><^" .. vim.pesc(name) .. "$>")
    -- In the group, outside its tests.
    n.feed([[5G\t]])
    expect_output("<test/a_spec.lua><^group >")
    n.feed([[\p]])
    expect_output("<test/a_spec.lua><>")
    n.feed([[\m]])
    expect_output("<><>")

    -- Only busted can do these.
    for _, case in ipairs({
      { [[3G\ct]], "Coverage doesn't work with `make test`" },
      { [[\cp]], "Coverage doesn't work with `make test`" },
      { [[\cm]], "Coverage doesn't work with `make test`" },
      { [[3G\d]], "Debugging only works with busted tests, but these run with `make test`" },
    }) do
      local keys, message = unpack(case)
      n.command("messages clear")
      n.feed(keys)
      t.retry(nil, 5000, function()
        t.eq(message, n.exec_capture("messages"))
      end)
      expect_output("<><>")
    end
  end)
end)
