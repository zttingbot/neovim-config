---Serving Python projects that don't use Django.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")
local python = require("test.helpers.python")

t.describe("Python servers", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("python3", "--version")
    -- An active environment would win over the project's.
    n.command("unlet $VIRTUAL_ENV | unlet $CONDA_PREFIX")
  end)

  t.it("serve a FastAPI project, and test it with pytest", function()
    local dir = python.open_project({
      { "tests/test_a.py", "def test_a():\n    pass" },
      { "app/main.py", "from fastapi import FastAPI\n\napp = FastAPI()" },
      -- Stands in for the real one, which installs many packages. Python finds
      -- it first, because the project's folder comes before installed packages.
      { "fastapi/__init__.py", "" },
      { "fastapi/__main__.py", 'import os, sys\n\nprint("fake", sys.argv[1:], os.getcwd())' },
      python.PROJECT,
    })
    n.feed([[\s]])
    lang.expect_output("fake ['dev'] " .. dir)
    n.feed([[\m]])
    lang.expect_output("1 passed")
    -- From the folder above `app`, where the project's imports start.
    n.command("edit " .. dir .. "/app/main.py")
    n.feed([[\s]])
    lang.expect_output("fake ['dev'] " .. dir)
  end)

  t.it("say when no framework serves the project", function()
    config.open_project({ { "main.py", "" }, python.PROJECT })
    n.feed([[\s]])
    lang.expect_message("No server found for this project. Looked for Django, FastAPI")
    t.eq(nil, lang.output())
  end)
end)
