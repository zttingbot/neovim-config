---Python commands: run, test, rerun and coverage.
---
---Neovim's current directory is never in the project, so these also check that
---a command finds the project and interpreter of the current file.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")
local python = require("test.helpers.python")

local PROJECT = { "pyproject.toml", '[project]\nname = "app"\nversion = "1"' }

local expect_output = lang.expect_output
local expect_quickfix = lang.expect_quickfix
local marked_lines = lang.marked_lines

---Create a project with pytest and open its first file.
---@param files { [1]: string, [2]: string }[] path and content
---@return string dir
local function open_project(files)
  local dir = config.open_project(files)
  python.add_venv(dir)
  return dir
end

---Wait for a warning.
---@param text string
local function expect_warning(text)
  t.retry(nil, 30000, function()
    local messages = n.exec_capture("messages")
    assert(messages:find(text, 1, true), ("no %q in: %s"):format(text, messages))
  end)
end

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

  t.it("test a file or the project", function()
    local dir = open_project({
      { "tests/test_a.py", "from app import fail\n\n\ndef test_a():\n    fail()" },
      { "tests/test_b.py", "def test_b():\n    assert False" },
      { "app.py", "def fail():\n    raise ValueError" },
      PROJECT,
    })
    n.feed([[\p]])
    expect_quickfix(dir, { "tests/test_a.py:5", "app.py:2" })
    n.feed([[\m]])
    expect_quickfix(dir, { "tests/test_a.py:5", "app.py:2", "tests/test_b.py:2" })
  end)

  t.it("test only the last failures", function()
    local dir = open_project({
      { "tests/test_a.py", "def test_good():\n    pass\n\n\ndef test_bad():\n    assert False" },
      { "tests/test_b.py", "def test_b():\n    pass" },
      PROJECT,
    })
    n.feed([[\m]])
    expect_quickfix(dir, { "tests/test_a.py:6" })
    n.command("%s/False/True/")
    n.feed([[\f]])
    expect_quickfix(dir, {})
    expect_output("1 passed")
  end)

  t.it("test the whole project when only a pytest file marks it", function()
    for _, marker in ipairs({ "pytest.toml", ".pytest.toml", "pytest.ini", ".pytest.ini" }) do
      local dir = open_project({
        { "tests/unit/test_unit.py", "def test_unit():\n    assert False" },
        { "tests/other/test_other.py", "def test_other():\n    assert False" },
        { marker, vim.endswith(marker, ".toml") and "[pytest]" or "[pytest]\naddopts =" },
      })
      n.feed([[\m]])
      expect_quickfix(dir, { "tests/other/test_other.py:2", "tests/unit/test_unit.py:2" })
    end
  end)

  t.it("find the project as pytest does, past the settings of other tools", function()
    local flake8 = { "tests/unit/setup.cfg", "[flake8]\nmax-line-length = 100" }
    local ruff = { "tests/unit/pyproject.toml", "[tool.ruff]\nline-length = 100" }
    for _, case in ipairs({
      { PROJECT, flake8 },
      { PROJECT, { "tests/unit/tox.ini", "[flake8]\nmax-line-length = 100" } },
      { { "setup.py", "" }, flake8 },
      { { "tox.ini", "[pytest]\naddopts =" }, ruff },
      { { "setup.cfg", "[tool:pytest]\naddopts =" }, ruff },
      { { "pyproject.toml", "[tool.pytest.ini_options]\naddopts = ''" }, ruff },
      -- Without anything better, any of these files marks the project.
      { { "tox.ini", "[tox]\nskipsdist = true" } },
    }) do
      local dir = open_project(vim.list_extend({
        { "tests/unit/test_unit.py", "def test_unit():\n    assert False" },
        { "tests/other/test_other.py", "def test_other():\n    assert False" },
      }, case))
      n.feed([[\m]])
      expect_quickfix(dir, { "tests/other/test_other.py:2", "tests/unit/test_unit.py:2" })
    end
  end)

  t.it("test only the function or class under the cursor", function()
    config.need_parsers("python")
    open_project({
      {
        "test_a.py",
        [[
import unittest
import pytest


def test_one():
    def inner():
        pass
    inner()


@pytest.mark.parametrize("x", [1, 2])
def test_many(x):
    assert x


class TestGroup:
    size = 1

    async def helper(self):
        pass

    def test_method(self):
        pass

    def test_other(self):
        pass


class Old(unittest.TestCase):
    def test_old(self):
        pass


def test_broken():
    assert False]],
      },
      PROJECT,
    })
    -- In a function inside the test.
    n.feed([[7G\t]])
    expect_output("collected 1 item")
    expect_output("1 passed")
    -- On the decorator.
    n.feed([[11G\t]])
    expect_output("2 passed")
    -- In the indent, on the line that starts the method.
    n.feed([[22G0\t]])
    expect_output("1 passed")
    -- In the class, outside its methods.
    n.feed([[17G\t]])
    expect_output("2 passed")
    n.feed([[31G\t]])
    expect_output("1 passed")
    n.feed([[35G\t]])
    expect_output("1 failed")

    n.feed([[20G\t]])
    expect_warning("pytest doesn't see a test here")
    n.feed([[1G\t]])
    expect_warning("The cursor isn't in a test")
  end)

  t.it("test functions and classes with the names that the project configures", function()
    config.need_parsers("python")
    open_project({
      {
        "test_a.py",
        [[
def check_one():
    print("ran one")
    assert False


class Suite:
    def check_two(self):
        print("ran two")
        assert False


def test_unused():
    pass]],
      },
      { "pytest.ini", "[pytest]\npython_functions = check_*\npython_classes = Suite" },
    })
    n.feed([[2G\t]])
    expect_output("ran one")
    n.feed([[8G\t]])
    expect_output("ran two")
    n.feed([[13G\t]])
    expect_warning("pytest doesn't see a test here")
  end)

  t.it("say when pytest is missing", function()
    local dir = config.open_project({ { "test_a.py", "def test_a():\n    pass" }, PROJECT })
    local made = vim.system({ "python3", "-m", "venv", "--without-pip", dir .. "/.venv" }):wait()
    t.skip(made.code ~= 0, "can't create a virtual environment")
    n.feed([[\p]])
    expect_warning("this project's Python doesn't have pytest")
  end)

  t.it("mark covered and uncovered lines until cleared, also when a test fails", function()
    local dir = open_project({
      { "src/sign.py", "def sign(x):\n    # Why.\n    if x < 0:\n        return -1\n\n    return 1" },
      { "test_sign.py", "from src.sign import sign\n\n\ndef test_sign():\n    assert sign(1) == 0" },
      PROJECT,
    })
    n.command("edit " .. dir .. "/test_sign.py")
    n.feed([[\cp]])
    n.command("edit " .. dir .. "/src/sign.py")
    t.retry(nil, 30000, function()
      t.eq({ 4 }, marked_lines(false))
    end)
    t.eq({ 1, 3, 6 }, marked_lines(true))
    -- Only the caches that pytest always leaves.
    local left = vim.tbl_filter(function(name)
      return vim.startswith(name, ".coverage")
    end, n.fn.readdir(dir))
    t.eq({}, left)

    n.feed([[\cc]])
    t.eq({}, marked_lines(false))
    t.eq({}, marked_lines(true))
  end)

  t.it("cover the test under the cursor, or the project", function()
    config.need_parsers("python")
    local dir = open_project({
      {
        "test_a.py",
        "import a\n\n\ndef test_one():\n    a.one()\n\n\ndef test_two():\n    a.two()",
      },
      { "a.py", "def one():\n    return 1\n\n\ndef two():\n    return 2" },
      PROJECT,
    })
    n.feed([[5G\ct]])
    n.command("edit " .. dir .. "/a.py")
    t.retry(nil, 30000, function()
      t.eq({ 6 }, marked_lines(false))
    end)
    n.feed([[\cm]])
    t.retry(nil, 30000, function()
      t.eq({ 1, 2, 5, 6 }, marked_lines(true))
    end)
  end)

  t.it("don't show the coverage of a replaced run when the next one fails", function()
    local dir = open_project({
      { "test_a.py", "def test_a():\n    pass" },
      {
        "conftest.py",
        "import time\n\n\ndef pytest_unconfigure():\n    print('report written', flush=True)\n    time.sleep(60)",
      },
      PROJECT,
    })
    n.feed([[\cp]])
    expect_output("report written")
    -- Fails before pytest-cov can write a report.
    vim.fn.writefile({ "raise RuntimeError('broken')" }, dir .. "/conftest.py")
    n.feed([[\cp]])
    expect_warning(" failed")
    t.eq({}, marked_lines(true))
  end)

  t.it("remove a file's coverage marks when it changes", function()
    open_project({ { "test_a.py", "def test_a():\n    pass" }, PROJECT })
    n.feed([[\cp]])
    t.retry(nil, 30000, function()
      t.eq({ 1, 2 }, marked_lines(true))
    end)
    n.feed("Gopass<Esc>")
    t.eq({}, marked_lines(true))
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
