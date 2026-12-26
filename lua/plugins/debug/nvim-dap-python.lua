---nvim-dap-python: debug Python files and modules with debugpy.
---
---debugpy runs from mason's own copy but starts the script with the project's
---interpreter, which `lua/langs/providers/python/interpreter.lua` finds, so
---projects don't need it installed. A `.env` file in the current directory is
---loaded into the script's environment. `lua/langs/providers/python/debug.lua`
---decides what to debug, and `<localleader>d` debugs the test at the cursor.
---`:nmap <leader>d` lists the debug keys.
---@see https://github.com/mfussenegger/nvim-dap-python
---@see :help dap-python

local debugger = require("langs.debug")
local interpreter = require("langs.providers.python.interpreter")
local python = require("langs.providers.python")
local python_debug = require("langs.providers.python.debug")

---Offered again at the prompt.
---@type string?
local last_module

---Debug a module, after asking for its name. Not one of nvim-dap's
---configurations, because with two `<leader>dc` would show a menu.
---@param extra? table settings added to the configuration
local function debug_module(extra)
  vim.ui.input({ prompt = "Python module: ", default = last_module }, function(module)
    if not module or module == "" then
      return
    end
    last_module = module
    local settings = vim.tbl_extend("force", python_debug.module(module), extra or {})
    debugger.start(python, "Module " .. module, settings)
  end)
end

---Debug a module, stepping into library code too.
local function debug_module_and_libraries()
  debug_module({ justMyCode = false })
end

---@type LazyKeysSpec[]
local KEYS = {
  { "<leader>dm", debug_module, desc = "Debug a Python module" },
  { "<leader>dM", debug_module_and_libraries, desc = "Debug a Python module, including library code" },
}

---@type LazySpec
return {
  "mfussenegger/nvim-dap-python",
  dependencies = {
    "mfussenegger/nvim-dap",
    -- mason's `setup()` puts `debugpy-adapter` on `$PATH`.
    "mason-org/mason.nvim",
  },
  -- `<leader>dc` loads only nvim-dap, so debugpy must be registered by the time
  -- a Python buffer exists.
  ft = "python",
  keys = KEYS,
  opts = {
    -- The defaults add test and remote entries, and a menu on every start.
    include_configs = false,
  },
  ---Register debugpy and what to debug with it. `setup()` also takes the
  ---debugger's path, so `opts` alone can't express it.
  ---@param _ LazyPlugin
  ---@param opts table
  config = function(_, opts)
    local dap = require("dap")
    local dap_python = require("dap-python")
    dap_python.resolve_python = interpreter.find
    dap_python.setup("debugpy-adapter", opts)
    dap.configurations.python = { debugger.current(python) }

    dap.adapters.python = debugger.save_first(python, dap.adapters.python)
    -- The name VS Code's `launch.json` uses.
    dap.adapters.debugpy = dap.adapters.python
  end,
}
