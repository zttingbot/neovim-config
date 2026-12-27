---Django projects: serving them, and running and debugging their tests.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")
local python = require("test.helpers.python")

local MANAGE = {
  "manage.py",
  [[
import os
import sys

from django.core.management import execute_from_command_line

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "site_settings")
if sys.argv[1:] == ["runserver"]:
    print("would serve from", os.path.basename(os.getcwd()))
else:
    execute_from_command_line(sys.argv)]],
}

local TESTS = {
  "shop/tests/test_cart.py",
  [[
from django.conf import settings
from django.test import SimpleTestCase


class CartTest(SimpleTestCase):
    def test_empty(self):
        print("ran empty", settings.SECRET_KEY)

    def test_full(self):
        print("ran full")
        assert False]],
}

---@param ... { [1]: string, [2]: string } more files
---@return string dir
local function open_django(...)
  return python.open_project({
    TESTS,
    MANAGE,
    { "site_settings.py", 'SECRET_KEY = "secret"' },
    { "shop/__init__.py", "" },
    { "shop/tests/__init__.py", "" },
    { "shop/tests/test_other.py", (TESTS[2]:gsub("ran ", "other ")) },
    ...,
  })
end

t.describe("Python Django commands", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("python3", "--version")
    -- An active environment would win over the project's.
    n.command("unlet $VIRTUAL_ENV | unlet $CONDA_PREFIX")
  end)

  t.it("serve a Django project from any of its files", function()
    local dir = open_django()
    n.feed([[\s]])
    lang.expect_output("would serve from " .. vim.fs.basename(dir))
  end)

  t.it("test a Django project with its own runner", function()
    config.need_parsers("python")
    local dir = open_django(python.PROJECT)
    n.feed([[7G\t]])
    lang.expect_output("ran empty secret")
    lang.expect_output("Ran 1 test")
    n.feed([[5G\t]])
    lang.expect_output("Ran 2 tests")
    n.feed([[\p]])
    lang.expect_quickfix(dir, { "shop/tests/test_cart.py:11" })
    n.feed([[\m]])
    lang.expect_output("Ran 4 tests")

    n.feed([[\cp]])
    lang.expect_message("Coverage doesn't work with `manage.py test`")
    n.feed([[\f]])
    lang.expect_message("Only pytest knows the last failures, but these tests run with `manage.py test`")
  end)

  t.it("test a Django project with pytest when it sets up pytest-django", function()
    config.need_parsers("python")
    open_django({ "pytest.ini", "[pytest]\nDJANGO_SETTINGS_MODULE = site_settings\naddopts = -s" })
    n.feed([[7G\t]])
    lang.expect_output("ran empty secret")
    lang.expect_output("1 passed")
  end)

  t.it("debug the Django test under the cursor", function()
    config.need_parsers("python")
    n.command("Lazy load nvim-dap-python")
    t.skip(n.fn.executable("debugpy-adapter") == 0, "no debugpy")
    open_django()
    n.feed([[7G<Space>db\d]])
    lang.expect_stopped("test_cart.py:7")
    n.feed("<Space>dc")
    lang.expect_output("Ran 1 test")
    lang.expect_ended()
    config.expect_no_errors()
  end)
end)
