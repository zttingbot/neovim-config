---nvim-dap-python: debug Python files and modules with debugpy.
---
---debugpy runs from mason's own copy but starts the script with the project's
---interpreter, which `lua/langs/providers/python/interpreter.lua` finds, so projects don't
---need it installed. A `.env` file in the current directory is loaded into the
---script's environment. `lua/langs/providers/python/debug.lua` decides what to debug, and
---`<localleader>d` debugs the test at the cursor.
---`:nmap <leader>d` lists the debug keys.
---@see https://github.com/mfussenegger/nvim-dap-python
---@see :help dap-python

local files = require("langs.files")
local interpreter = require("langs.providers.python.interpreter")
local python_debug = require("langs.providers.python.debug")
local target = require("langs.providers.python.target")

---@type LazyKeysSpec[]
local KEYS = {
  { "<leader>dm", python_debug.module, desc = "Debug a Python module" },
  { "<leader>dM", python_debug.module_and_libraries, desc = "Debug a Python module, including library code" },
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
    dap.configurations.python = python_debug.configurations

    -- Save on every start, reruns included, because Python reads from disk.
    local start_debugpy = dap.adapters.python
    dap.adapters.python = function(...)
      if files.save(target.filetypes) then
        start_debugpy(...)
      end
    end
    -- The name VS Code's `launch.json` uses.
    dap.adapters.debugpy = dap.adapters.python
  end,
}
