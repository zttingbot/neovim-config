---Python commands: run and rerun.
---
---Neovim's current directory is never in the project, so these also check that
---a command finds the project and interpreter of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")
local python = require("test.helpers.python")

local PROJECT = python.PROJECT

local expect_output = lang.expect_output
local expect_quickfix = lang.expect_quickfix
local open_project = python.open_project

t.describe("Python commands", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("python3", "--version")
    -- An active environment would win over the project's.
    n.command("unlet $VIRTUAL_ENV | unlet $CONDA_PREFIX")
  end)

  t.it("run a file from the project's folder, after saving", function()
    local dir = open_project({
      { "my app/main.py", 'import os, sys\n\nprint("old", os.path.basename(os.getcwd()), sys.prefix)' },
      PROJECT,
    })
    n.command("%s/old/new/")
    n.feed([[\r]])
    expect_output(("new %s %s/.venv"):format(vim.fs.basename(dir), dir))
  end)

  t.it("prefer the active virtual environment", function()
    local dir = open_project({ { "main.py", "import sys\n\nprint('prefix', sys.prefix)" }, PROJECT })
    vim.fn.mkdir(dir .. "/other")
    python.add_venv(dir .. "/other")
    n.command(("let $VIRTUAL_ENV = '%s/other/.venv'"):format(dir))
    n.feed([[\r]])
    expect_output(("prefix %s/other/.venv"):format(dir))
  end)

  t.it("run a file with arguments, and rerun it from another file", function()
    local dir = open_project({
      { "main.py", 'import sys\n\nprint("first", len(sys.argv), sys.argv[1])' },
      { "user/user.py", "" },
      PROJECT,
    })
    n.feed([[\R'two words'<CR>]])
    expect_output("first 2 two words")

    n.command("%s/first/second/")
    n.command("edit " .. dir .. "/user/user.py")
    n.feed([[\l]])
    expect_output("second 2 two words")
  end)

  t.it("list where an exception came from, without Python's own code", function()
    local dir = open_project({
      { "main.py", "import other\n\nother.read('nope')" },
      { "other.py", "import json\n\n\ndef read(text):\n    return json.loads(text)" },
      PROJECT,
    })
    n.feed([[\r]])
    expect_quickfix(dir, { "main.py:3", "other.py:5" })

    n.command("%s/'nope'/'1'/")
    n.feed([[\r]])
    expect_quickfix(dir, {})
  end)

  t.it("list a syntax error", function()
    local dir = open_project({ { "main.py", "x = 1\ny = = 2" }, PROJECT })
    n.feed([[\r]])
    expect_quickfix(dir, { "main.py:2" })
  end)

  t.it("remove their keys when the filetype changes", function()
    config.open_project({ { "main.py", "" }, PROJECT })
    local function has_key(lhs)
      return n.exec_lua(function(key)
        return vim.fn.maparg(key, "n", false, true).buffer == 1
      end, lhs)
    end
    t.eq(true, has_key([[\m]]))
    n.command("set filetype=text")
    t.eq(false, has_key([[\m]]))
    t.eq(false, has_key([[\o]]))
    config.expect_no_errors()
  end)
end)
