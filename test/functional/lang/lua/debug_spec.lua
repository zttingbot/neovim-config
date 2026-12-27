---Debugging Lua: files, single tests, reruns and what is missing.
---
---Neovim's current directory is never in the project, so these also check that
---the debugger gets the project and interpreter of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")
local lua = require("test.helpers.lua")

local expect_console = lang.expect_console
local expect_ended = lang.expect_ended
local expect_stopped = lang.expect_stopped

---Skip the test when `lua` is missing or the debugger doesn't load in it.
local function need_lua()
  config.need_command("lua", "-e", "assert(_VERSION < 'Lua 5.5')")
end

t.describe("Lua debugging without the debugger", function()
  t.before_each(config.start)

  t.it("explains how to install it", function()
    config.open_project({ { "main.lua", 'print("ran")' } })
    -- Hides the installed debugger.
    n.command("Lazy load nvim-dap | let $MASON = tempname()")
    n.feed("<Space>dc")
    t.retry(nil, 5000, function()
      assert(n.exec_capture("messages"):find("`:MasonToolsInstall` installs it", 1, true))
    end)
    expect_ended()
  end)
end)

t.describe("Lua debugging", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("node", "--version")
    local installed = n.exec_lua(function()
      return vim.uv.fs_stat(vim.env.MASON .. "/share/local-lua-debugger-vscode") ~= nil
    end)
    t.skip(not installed, "no local-lua-debugger-vscode")
  end)

  t.it("debugs a file from the project's folder, after saving, and reruns the open one", function()
    need_lua()
    local dir = config.open_project({
      { "my app's/main.lua", 'local name = "old"\nprint(name, arg[0], io.open("app-1.rockspec") ~= nil)' },
      { "other.lua", 'print("old other")' },
      { "app-1.rockspec", "" },
    })
    n.command("%s/old/new/")
    n.feed("2G<Space>db<Space>dc")
    expect_stopped("main.lua:2")
    n.feed("<Space>dc")
    expect_console("new\tmy app's/main.lua\ttrue")
    expect_ended()

    n.command("edit " .. dir .. "/other.lua")
    n.command("%s/old/new/")
    n.feed("<Space>dl")
    expect_console("new other")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("debugs a file that uses `vim` in Neovim", function()
    config.open_project({ { "main.lua", 'local name = vim.fs.basename("/a/neovim")\nprint("in " .. name)' } })
    n.feed("2G<Space>db<Space>dc")
    expect_stopped("main.lua:2")
    n.feed("<Space>dc")
    expect_console("in neovim")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("stops only at errors that nothing catches", function()
    need_lua()
    config.open_project({
      {
        "main.lua",
        [[
print("table", type(select(2, pcall(error, {}))))
print("assert", pcall(assert, false, "caught"))
print("wrap", type(select(2, pcall(coroutine.wrap(function()
  error({})
end)))))
local missing
print(missing.field)]],
      },
    })
    n.feed("<Space>dc")
    expect_stopped("main.lua:7")
    expect_console("table\ttable")
    expect_console("assert\tfalse\tcaught")
    expect_console("wrap\ttable")
    expect_console("attempt to index a nil value")
    n.feed("<Space>dc")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("stops in coroutines, and finishes when stepping out of one", function()
    need_lua()
    config.open_project({
      { "main.lua", 'local double = coroutine.wrap(function(x)\n  return x * 2\nend)\nprint("got", double(4))' },
    })
    n.feed("2G<Space>db<Space>dc")
    expect_stopped("main.lua:2")
    n.feed("<Space>do")
    expect_console("got\t8")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("gives a file that reads input none, instead of hanging", function()
    need_lua()
    config.open_project({ { "main.lua", 'print("read", io.read(), io.stdin:read())' } })
    n.feed("<Space>dc")
    expect_console("read\tnil\tnil")
    expect_ended()
  end)

  t.it("shows a syntax error in the console", function()
    need_lua()
    config.open_project({ { "main.lua", "x = 1\ny = = 2" } })
    n.feed("<Space>dc")
    expect_console("main.lua:2: unexpected symbol")
    expect_ended()
  end)

  t.it("explains that the debugger doesn't load in Lua 5.5", function()
    -- Not `lua`, which has to be older for the other tests.
    config.need_command("lua5.5", "-v")
    local dir = config.open_project({
      { "main.lua", 'print("ran")' },
      { "lua", '#!/bin/sh\nexec lua5.5 "$@"' },
    })
    assert(vim.fn.setfperm(dir .. "/lua", "rwxr-xr-x") == 1)
    n.feed("<Space>dc")
    expect_console("The debugger doesn't load in Lua 5.5")
    expect_ended()
  end)

  t.it("debugs only the test under the cursor, and reruns it from another file", function()
    need_lua()
    local dir = config.open_project({
      {
        "spec/a_spec.lua",
        [[
describe("it's", function()
  it("one", function()
    print("one")
  end)

  it("two", function()
    print("old", require("app"))
    assert.equal(1, 2)
  end)
end)]],
      },
      { "src/app.lua", 'return "app"' },
    })
    lua.add_lua(dir)
    n.command("%s/old/new/")
    n.feed([[3G<Space>db7G<Space>db\d]])
    expect_stopped("a_spec.lua:7")
    n.feed("<Space>dc")
    expect_console("new\tapp")
    -- Not an error, which it would be if the debugger changed what fails.
    expect_console("0 successes / 1 failure / 0 errors")
    expect_ended()

    n.command("edit " .. dir .. "/src/app.lua")
    n.feed("<Space>dl")
    expect_stopped("a_spec.lua:7")
    n.feed("<Space>dt")
    expect_ended()
    config.expect_no_errors()
  end)
end)
