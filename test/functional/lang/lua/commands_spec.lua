---Lua commands: run and rerun.
---
---Neovim's current directory is never in the project, so these also check that
---a command finds the project and interpreter of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

local expect_output = lang.expect_output
local expect_quickfix = lang.expect_quickfix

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
end)
