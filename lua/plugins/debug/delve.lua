---Delve: debug Go packages and tests.
---
---Adds Go to nvim-dap without a plugin of its own. nvim-dap-go finds neither
---the module nor the test as reliably as `lua/langs/providers/go/target.lua`, which the
---other Go commands use too. `<localleader>d` debugs the test at the cursor.
---@see https://github.com/go-delve/delve/tree/master/Documentation/api/dap

local files = require("langs.files")
local go_debug = require("langs.providers.go.debug")
local target = require("langs.providers.go.target")

---@param config dap.Configuration
---@param on_config fun(config: dap.Configuration)
local function add_output(config, on_config)
  on_config(vim.tbl_extend("keep", config, {
    -- Delve would otherwise build into the project. A new name on every start,
    -- because the previous session may still be deleting its own.
    output = vim.fn.tempname(),
    -- Send what the program prints to the debug console.
    outputMode = "remote",
  }))
end

---Start Delve, after saving, because it builds from disk.
---@param callback fun(adapter: dap.Adapter)
local function start_delve(callback)
  if not files.save(target.filetypes) then
    return
  end
  local dap = require("dap")
  -- Delve restarts the package it already built, even when asked for another
  -- one. Without this, nvim-dap stops it and starts a new one instead.
  dap.listeners.after.initialize.user_go = function(session)
    if session.config.type == "go" then
      session.capabilities.supportsRestartRequest = false
    end
  end
  -- Build errors and what the program prints appear only there.
  dap.repl.open({ height = 15 }, "botright split")
  callback({
    type = "server",
    port = "${port}",
    executable = { command = "dlv", args = { "dap", "--listen", "127.0.0.1:${port}" } },
    enrich_config = add_output,
  })
end

---@type LazySpec
return {
  -- lazy.nvim merges this with the spec in `lua/plugins/debug/nvim-dap.lua`.
  "mfussenegger/nvim-dap",
  opts = {
    adapters = { go = start_delve },
    configurations = { go = go_debug.configurations },
  },
}
