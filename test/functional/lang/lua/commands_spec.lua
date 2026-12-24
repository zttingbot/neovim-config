---Lua commands: run, test and rerun.
---
---Neovim's current directory is never in the project, so these also check that
---a command finds the project and interpreter of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")
local lua = require("test.helpers.lua")

local expect_output = lang.expect_output
local expect_quickfix = lang.expect_quickfix

---Create a project with busted and open its first file.
---@param files { [1]: string, [2]: string }[] path and content
---@return string dir
local function open_project(files)
  local dir = config.open_project(files)
  lua.add_lua(dir)
  return dir
end

t.describe("Lua commands", function()
  t.before_each(config.start)

  t.it("have the shared keys, but none to build", function()
    n.command("enew | setfiletype lua")
    local function desc(lhs)
      return n.exec_lua(function(key)
        return vim.fn.maparg(key, "n", false, true).desc
      end, lhs)
    end
    t.eq("Run Lua file", desc([[\r]]))
    t.eq("Run Lua file with arguments", desc([[\R]]))
    t.eq("Test Lua test or group under cursor", desc([[\t]]))
    t.eq("Test Lua file", desc([[\p]]))
    t.eq("Test Lua project", desc([[\m]]))
    t.eq("Rerun last command", desc([[\l]]))
    t.eq("Toggle output", desc([[\o]]))
    t.eq(nil, desc([[\b]]))
    n.command("set filetype=text")
    t.eq(nil, desc([[\r]]))
    config.expect_no_errors()
  end)

  t.it("run a file from the project's folder, after saving, and rerun it from another", function()
    config.need_command("lua", "-v")
    local dir = config.open_project({
      { "my app/main.lua", 'print("old", (...), io.open("app-1.rockspec") ~= nil)' },
      { "other.lua", "" },
      { "app-1.rockspec", "" },
    })
    n.command("%s/old/new/")
    n.feed([[\R'two words'<CR>]])
    expect_output("two words")
    expect_output("true")

    n.command("%s/new/newer/")
    n.command("edit " .. dir .. "/other.lua")
    n.feed([[\l]])
    expect_output("newer")
  end)

  t.it("run a file that uses `vim` in Neovim", function()
    config.open_project({ { "main.lua", 'print("in " .. vim.fs.basename("/a/neovim"))' } })
    n.feed([[\r]])
    expect_output("in neovim")

    n.command("%s/print/error/")
    n.feed([[\r]])
    t.retry(nil, 5000, function()
      assert(n.exec_capture("messages"):find("nvim main.lua failed", 1, true))
    end)
  end)

  t.it("choose the interpreter for the code as it is now, not as last saved", function()
    config.need_command("lua", "-v")
    config.open_project({ { "main.lua", 'print("no editor")' } })
    n.command([[%s/"no editor"/"in " .. vim.fs.basename("\/a\/neovim")/]])
    n.feed([[\r]])
    expect_output("in neovim")
  end)

  t.it("list the places of an error, once each, until it is fixed", function()
    config.need_command("lua", "-v")
    local dir = config.open_project({
      { "my app/main.lua", 'local ok = false\nrequire("other").check(ok)\nprint("done")' },
      { "other.lua", "local M = {}\nfunction M.check(ok)\n  if not ok then error('no') end\nend\nreturn M" },
      { "app-1.rockspec", "" },
    })
    n.feed([[\r]])
    expect_quickfix(dir, { "other.lua:3", "my app/main.lua:2" })

    n.command("%s/false/true/")
    n.feed([[\r]])
    expect_quickfix(dir, {})
  end)

  t.it("list a syntax error", function()
    config.need_command("lua", "-v")
    local dir = config.open_project({ { "main.lua", "x = 1\ny = = 2" } })
    n.feed([[\r]])
    expect_quickfix(dir, { "main.lua:2" })
  end)

  t.it("list a file whose path Lua shortens", function()
    local folder = ("long-name-"):rep(6)
    local dir = config.open_project({
      { folder .. "/main.lua", "vim.opt.runtimepath:prepend(vim.fn.getcwd())\nrequire('app').fail()" },
      { folder .. "/lua/app/init.lua", "return {\n  fail = function()\n    error('no')\n  end,\n}" },
      -- Has the same name, but isn't the one that failed.
      { folder .. "/init.lua", "\n\n\n" },
      { folder .. "/app-1.rockspec", "" },
    })
    n.feed([[\r]])
    expect_quickfix(dir, { folder .. "/lua/app/init.lua:3", folder .. "/main.lua:2" })
  end)

  t.it("list failed tests, and errors in the code they call", function()
    local dir = open_project({
      {
        "spec/a_spec.lua",
        [[
it("fails", function()
  assert.is_true(false)
end)

it("has an error", function()
  require("app").fail()
end)]],
      },
      { "spec/b_spec.lua", "x = = 1" },
      { "src/app.lua", "return {\n  fail = function()\n    error('no')\n  end,\n}" },
    })
    n.feed([[\p]])
    expect_quickfix(dir, { "spec/a_spec.lua:2", "src/app.lua:3", "spec/a_spec.lua:6" })
    n.command("edit " .. dir .. "/spec/b_spec.lua")
    n.feed([[\p]])
    expect_quickfix(dir, { "spec/b_spec.lua:1" })
  end)

  t.it("explain that busted is missing", function()
    config.need_command("lua", "-v")
    config.open_project({
      { "spec/a_spec.lua", 'it("a", function() end)' },
      -- Hides any busted installed on this computer.
      { "lua", '#!/bin/sh\nexport LUA_PATH="./?.lua"\nexec lua "$@"' },
    })
    local lua_path = vim.fs.joinpath(n.fn.expand("%:p:h:h"), "lua")
    assert(vim.fn.setfperm(lua_path, "rwxr-xr-x") == 1)
    n.feed([[\p]])
    t.retry(nil, 5000, function()
      assert(n.exec_capture("messages"):find("this project's Lua doesn't have busted", 1, true))
    end)
  end)

  t.it("test a file or the project", function()
    open_project({
      { "spec/a_spec.lua", 'it("a", function() assert.is_true(require("app")) end)' },
      { "spec/b_spec.lua", 'it("b", function() end)' },
      { "src/app.lua", "return true" },
      -- Must not replace the interpreter.
      { ".busted", 'return { default = { lua = "false" } }' },
    })
    n.feed([[\p]])
    expect_output("1 success")
    n.feed([[\m]])
    expect_output("2 successes")
  end)

  t.it("test only the test or group under the cursor", function()
    open_project({
      {
        "spec/a_spec.lua",
        [==[
local add = function(a, b) return a + b end

describe("add (+)", function()
  it("adds", function()
    print("ran adds")
  end)

  it("adds 100% = \"all\"", function()
    print("ran all")
  end)

  describe([[of none]], function()
    it("is 0", function() end)
    it("is still 0", function() end)
  end)

  for _, x in ipairs({ 1, 2, 3 }) do
    it("adds " .. x .. " in a loop", function()
      add(x, x)
    end)
  end
end)

it("adds", function() end)]==],
      },
    })
    n.feed([[5G\t]])
    expect_output("ran adds")
    expect_output("1 success")
    -- In the indent, on the line that starts the test.
    n.feed([[8G0\t]])
    expect_output("ran all")
    expect_output("1 success")
    -- In the group, outside its tests.
    n.feed([[12G\t]])
    expect_output("2 successes")
    -- The name isn't known, so every test in the group could be the one.
    n.feed([[19G\t]])
    expect_output("7 successes")
    n.feed([[24G\t]])
    expect_output("1 success")

    n.feed([[\o]])
    n.feed([[1G\t]])
    t.retry(nil, 5000, function()
      assert(n.exec_capture("messages"):find("The cursor isn't in a test", 1, true))
    end)
    t.eq(nil, lang.output())
  end)
end)
