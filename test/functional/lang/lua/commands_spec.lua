---Lua commands: run, test, rerun and coverage.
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
local marked_lines = lang.marked_lines

---Create a project with busted and LuaCov, and open its first file.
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
    t.eq("Cover Lua test or group under cursor", desc([[\ct]]))
    t.eq("Cover Lua file", desc([[\cp]]))
    t.eq("Cover Lua project", desc([[\cm]]))
    t.eq("Debug Lua test under cursor", desc([[\d]]))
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

  t.it("run in the folder of the best project marker, even if another is nearer", function()
    config.need_command("lua", "-v")
    local files = {
      { "a/b/c/main.lua", 'print("ran in " .. io.open("name.txt"):read())' },
      { "name.txt", "top" },
      { "a/name.txt", "a" },
      { "a/b/name.txt", "b" },
      { "a/b/c/name.txt", "c" },
    }
    -- Each case leaves out the best marker of the one before.
    local markers = { { ".busted", "return {}" }, { "a/app-1.rockspec", "" }, { "a/b/spec/a_spec.lua", "" } }
    for i, want in ipairs({ "top", "a", "b", "c" }) do
      config.open_project(vim.list_extend(vim.list_slice(files), markers, i))
      n.feed([[\r]])
      expect_output("ran in " .. want)
    end
  end)

  t.it("explain that a buffer without a file can't run", function()
    n.command("enew | setfiletype lua")
    n.feed([[\r]])
    t.retry(nil, 5000, function()
      assert(n.exec_capture("messages"):find("This buffer isn't a file on disk", 1, true))
    end)
    t.eq(nil, lang.output())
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

  t.it("list where an error came from, without installed packages", function()
    config.need_command("lua", "-v")
    local dir = config.open_project({
      {
        "main.lua",
        'package.path = "./lua_modules/share/lua/5.4/?.lua;" .. package.path\nrequire("library").fail()\nprint("done")',
      },
      { "lua_modules/share/lua/5.4/library.lua", "return {\n  fail = function()\n    error('no')\n  end,\n}" },
    })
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

  t.it("explain that LuaCov is missing", function()
    local dir = open_project({ { "spec/a_spec.lua", 'it("a", function() end)' } })
    -- Hides the installed LuaCov.
    local lines = vim.fn.readfile(dir .. "/lua")
    table.insert(lines, #lines, [[set -- -e 'package.preload["luacov.runner"] = error' "$@"]])
    vim.fn.writefile(lines, dir .. "/lua")
    n.feed([[\cp]])
    t.retry(nil, 5000, function()
      assert(n.exec_capture("messages"):find("this project's Lua doesn't have LuaCov", 1, true))
    end)
  end)

  t.it("mark covered and uncovered lines until cleared, also when a test fails", function()
    local dir = open_project({
      { "spec/sign_spec.lua", 'it("a", function()\n  assert.equal(0, require("sign")(1))\nend)' },
      {
        "src/sign.lua",
        "return function(x)\n  -- Why.\n  if x < 0 then\n    return -1\n  end\n\n  return 1\nend",
      },
    })
    n.feed([[\cp]])
    n.command("edit " .. dir .. "/src/sign.lua")
    t.retry(nil, 30000, function()
      t.eq({ 4 }, marked_lines(false))
    end)
    t.eq({ 3, 7 }, marked_lines(true))
    expect_quickfix(dir, { "spec/sign_spec.lua:2" })
    local left = n.fn.readdir(dir)
    table.sort(left)
    t.eq({ "lua", "spec", "src" }, left)

    n.feed([[\cc]])
    t.eq({}, marked_lines(false))
    t.eq({}, marked_lines(true))
  end)

  t.it("cover the test under the cursor, or the project without what `.luacov` excludes", function()
    local dir = open_project({
      {
        "spec/a_spec.lua",
        [[
local a = require("a")

it("one", function()
  a.one()
end)

it("two", function()
  a.two()
end)]],
      },
      { "src/a.lua", "local M = {}\nfunction M.one()\n  return 1\nend\nfunction M.two()\n  return 2\nend\nreturn M" },
      { ".luacov", 'return { exclude = { "_spec$" } }' },
    })
    n.feed([[4G\ct]])
    n.command("edit " .. dir .. "/src/a.lua")
    t.retry(nil, 30000, function()
      t.eq({ 6 }, marked_lines(false))
    end)
    n.command("edit " .. dir .. "/spec/a_spec.lua")
    t.eq({}, marked_lines(true))
    n.feed([[\cm]])
    n.command("edit " .. dir .. "/src/a.lua")
    t.retry(nil, 30000, function()
      t.eq({}, marked_lines(false))
      assert(vim.list_contains(marked_lines(true), 6))
    end)
  end)

  t.it("read a `.luacov` that sets globals, and show the error of a broken one", function()
    local dir = open_project({
      { "spec/a_spec.lua", 'it("a", function()\n  require("a")()\nend)' },
      { "src/a.lua", "return function()\n  return 1\nend" },
      { ".luacov", 'exclude = { "_spec$" }' },
    })
    n.feed([[\cp]])
    n.command("edit " .. dir .. "/src/a.lua")
    t.retry(nil, 30000, function()
      assert(vim.list_contains(marked_lines(true), 2))
    end)
    n.command("edit " .. dir .. "/spec/a_spec.lua")
    t.eq({}, marked_lines(true))

    vim.fn.writefile({ "exclude = {" }, dir .. "/.luacov")
    n.feed([[\cp]])
    expect_output(".luacov: ")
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

  t.it("test what busted's other names for tests and groups define", function()
    for _, group in ipairs({ "context", "insulate", "expose" }) do
      for _, test in ipairs({ "spec", "test" }) do
        local name = group .. " " .. test
        open_project({
          {
            "spec/a_spec.lua",
            ([[
%s("group", function()
  %s("one", function()
    print("ran %s")
  end)

  it("two", function() end)
end)

it("three", function() end)]]):format(group, test, name),
          },
        })
        n.feed([[3G\t]])
        expect_output("ran " .. name)
        expect_output("1 success")
        -- In the group, outside its tests.
        n.feed([[5G\t]])
        expect_output("2 successes")
      end
    end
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
