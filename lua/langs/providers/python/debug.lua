---What to debug in Python: the current file, a module or a single test.
---
---`lua/plugins/debug/nvim-dap-python.lua` starts debugpy for these.

local interpreter = require("langs.providers.python.interpreter")
local target = require("langs.providers.python.target")

local M = {}

---Offered again at the prompt.
---@type string?
local last_module

---@param name string
---@param settings table what to debug, and how it differs from the rest
---@return dap.Configuration
local function configuration(name, settings)
  return vim.tbl_extend("force", {
    type = "python",
    request = "launch",
    name = name,
    -- debugpy's default console can't answer `input()`.
    console = "integratedTerminal",
  }, settings)
end

---Debugs the current file from the project's folder, as running it does. A
---callable table, so nvim-dap looks at the current file on every start.
---@type dap.Configuration
local current_file = setmetatable({ type = "python", request = "launch", name = "Current file" }, {
  __call = function(self)
    local file = target.find("unit")
    if not file then
      return configuration(self.name, { program = require("dap").ABORT })
    end
    return configuration(self.name, {
      program = vim.fs.joinpath(file.cwd, file.arg),
      cwd = file.cwd,
      pythonPath = file.python,
    })
  end,
})

---What `<leader>dc` offers in a Python file.
---@type dap.Configuration[]
M.configurations = { current_file }

---Debug `python -m <name>`, after asking for the name. Not one of the
---configurations above, because with two `<leader>dc` would show a menu.
---@param extra? table settings added to the configuration
function M.module(extra)
  vim.ui.input({ prompt = "Python module: ", default = last_module }, function(module)
    if not module or module == "" then
      return
    end
    last_module = module
    local settings = {
      module = module,
      -- A module runs from the current directory, and the open file may belong
      -- to another project.
      pythonPath = function()
        return interpreter.find(vim.fn.getcwd())
      end,
    }
    require("dap").run(configuration("Module " .. module, vim.tbl_extend("force", settings, extra or {})))
  end)
end

---Debug a module, stepping into library code too.
function M.module_and_libraries()
  M.module({ justMyCode = false })
end

---Debug only one test or class.
---@param file user.python.File
function M.test(file)
  require("dap").run(configuration("Test at cursor", {
    module = "pytest",
    -- `-s` shows what the test prints while it runs.
    args = { "-s", file.test },
    cwd = file.cwd,
    pythonPath = file.python,
  }))
end

return M
