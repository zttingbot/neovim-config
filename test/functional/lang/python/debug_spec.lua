---Debugging Python with debugpy: files, single tests and reruns.
---
---Neovim's current directory is never in the project, so these also check that
---debugpy gets the project and interpreter of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")
local python = require("test.helpers.python")

local PROJECT = { "pyproject.toml", '[project]\nname = "app"\nversion = "1"' }

local expect_ended = lang.expect_ended
local expect_output = lang.expect_output
local expect_stopped = lang.expect_stopped

t.describe("Python debugging", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("python3", "--version")
    -- The plugin loads mason, which puts debugpy on `$PATH`.
    n.command("Lazy load nvim-dap-python")
    t.skip(n.fn.executable("debugpy-adapter") == 0, "no debugpy")
    -- An active environment would win over the project's.
    n.command("unlet $VIRTUAL_ENV | unlet $CONDA_PREFIX")
  end)

  t.it("debugs the current file with the project's interpreter", function()
    local dir = config.open_project({
      { "main.py", 'import sys\n\nprint("prefix", sys.prefix)' },
      PROJECT,
    })
    python.add_venv(dir)
    n.feed("3G<Space>db<Space>dc")
    expect_stopped("main.py:3")
    n.feed("<Space>dc")
    expect_output(("prefix %s/.venv"):format(dir))
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("debugs only the test under the cursor, and reruns it from another file", function()
    config.need_parsers("python")
    local dir = config.open_project({
      {
        "my tests/test_a.py",
        [[
from app import NAME


def test_one():
    print("one")


class TestGroup:
    def test_two(self):
        print("old", NAME)]],
      },
      { "app.py", 'NAME = "app"' },
      PROJECT,
    })
    python.add_venv(dir)
    n.command("%s/old/new/")
    n.feed([[5G<Space>db10G<Space>db]])
    n.feed([[10G\d]])
    expect_stopped("test_a.py:10")
    n.feed("<Space>dc")
    expect_output("new app")
    expect_output("1 passed")
    expect_ended()

    n.command("edit " .. dir .. "/app.py")
    n.feed("<Space>dl")
    expect_stopped("test_a.py:10")
    n.feed("<Space>dt")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("debugs a file from the project's folder, after saving, and reruns the open one", function()
    local dir = config.open_project({
      { "src/main.py", 'import os\n\nprint("old", os.getcwd(), "end")' },
      { "other.py", 'print("old other")' },
      PROJECT,
    })
    python.add_venv(dir)
    n.command("%s/old/new/")
    n.feed("<Space>dc")
    expect_output(("new %s end"):format(dir))
    expect_ended()

    n.command("edit " .. dir .. "/other.py")
    n.command("%s/old/new/")
    n.feed("<Space>dl")
    expect_output("new other")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("saves before starting a configuration of type `debugpy` too", function()
    local dir = config.open_project({ { "main.py", 'print("old", "source")' }, PROJECT })
    python.add_venv(dir)
    n.command("%s/old/new/")
    n.exec_lua(function(program)
      require("dap").run({
        type = "debugpy",
        request = "launch",
        name = "From launch.json",
        program = program,
        console = "integratedTerminal",
      })
    end, dir .. "/main.py")
    expect_output("new source")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("debugs a module from the current directory, after saving", function()
    local dir = config.open_project({
      { "app/main.py", 'import os\n\nprint("old", __name__, os.getcwd())' },
      PROJECT,
    })
    python.add_venv(dir)
    n.command("cd " .. dir)
    n.command("%s/old/new/")
    for _, case in ipairs({ { "<Space>dm", "default" }, { "<Space>dM", "all code" } }) do
      n.command("DapClearBreakpoints")
      n.feed("3G<Space>db")
      -- `<C-u>` clears the name offered from the last time.
      n.feed(case[1] .. "<C-u>app.main<CR>")
      expect_stopped("main.py:3")
      t.eq(
        case[2],
        n.exec_lua(function()
          return require("dap").session().config.justMyCode == false and "all code" or "default"
        end)
      )
      n.feed("<Space>dc")
      expect_output("new __main__ " .. dir)
      expect_ended()
    end
    config.expect_no_errors()
  end)
end)
