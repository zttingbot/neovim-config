---What to debug in Python: the current file, a module or a single test.
---
---`lua/plugins/debug/nvim-dap-python.lua` starts debugpy for these.

local interpreter = require("langs.providers.python.interpreter")

---@type user.langs.Debug
local M = { type = "python" }

---debugpy's default console can't answer `input()`.
local CONSOLE = "integratedTerminal"

---The current file, from the project's folder, as running it does.
---@param file user.python.File
function M.unit(file)
  return {
    program = vim.fs.joinpath(file.cwd, file.arg),
    cwd = file.cwd,
    pythonPath = file.python,
    console = CONSOLE,
  }
end

---Only one test or class.
---@param file user.python.File
function M.test(file)
  return {
    module = "pytest",
    -- `-s` shows what the test prints while it runs.
    args = { "-s", file.test },
    cwd = file.cwd,
    pythonPath = file.python,
    console = CONSOLE,
  }
end

---What `python -m <name>` runs.
---@param name string
---@return table
function M.module(name)
  return {
    module = name,
    -- A module runs from the current directory, and the open file may belong to
    -- another project.
    pythonPath = function()
      return interpreter.find(vim.fn.getcwd())
    end,
    console = CONSOLE,
  }
end

return M
