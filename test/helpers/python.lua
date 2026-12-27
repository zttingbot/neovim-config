---Helpers for testing Python projects.

local t = require("test.testutil")
local config = require("test.helpers")

local M = {}

---File that marks a folder as a project.
M.PROJECT = { "pyproject.toml", '[project]\nname = "app"\nversion = "1"' }

---Packages the Python specs need. Delete `.deps/python` after changing them.
local PYTHON_PACKAGES = { "pytest==9.2.0", "pytest-cov==7.1.0", "Django==6.1.4", "pytest-django==4.14.0" }

---Give a project a virtual environment with these. All projects share one in
---`.deps/`, which the first test creates. Skip the test if that fails, such as
---without a network.
---@param dir string
function M.add_venv(dir)
  local venv = vim.fs.joinpath(vim.fn.getcwd(), ".deps", "python")
  if not vim.uv.fs_stat(venv) then
    -- Renamed when complete, so a failed install isn't used later.
    local partial = ("%s.%d.tmp"):format(venv, vim.fn.getpid())
    local pip = { partial .. "/bin/python", "-m", "pip", "install", "--quiet" }
    local works = vim.fn.executable("python3") == 1
      and vim.system({ "python3", "-m", "venv", partial }):wait().code == 0
      and vim.system(vim.list_extend(pip, PYTHON_PACKAGES)):wait().code == 0
      and vim.uv.fs_rename(partial, venv)
    if not works then
      vim.fn.delete(partial, "rf")
    end
    t.skip(not works, "can't install pytest")
  end
  assert(vim.uv.fs_symlink(venv, vim.fs.joinpath(dir, ".venv")))
end

---Create a project with these packages and open its first file.
---@param files { [1]: string, [2]: string }[] path and content
---@return string dir
function M.open_project(files)
  local dir = config.open_project(files)
  M.add_venv(dir)
  return dir
end

return M
