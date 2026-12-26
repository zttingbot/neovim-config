---local-lua-debugger-vscode: debug Lua files and busted tests.
---
---Adds Lua to nvim-dap without a plugin of its own.
---`lua/langs/providers/lua/interpreter.lua` explains what the debugger needs and which
---projects are supported. `lua/langs/providers/lua/debug.lua` decides what to debug, and
---`<localleader>d` debugs the test at the cursor. In LuaJIT, so also in Neovim,
---a breakpoint stops again after each Lua function that its line calls.
---@see https://github.com/tomblind/local-lua-debugger-vscode

local files = require("langs.files")
local lua_debug = require("langs.providers.lua.debug")
local target = require("langs.providers.lua.target")

---Start the debugger, after saving, because Lua reads from disk.
---@param callback fun(adapter: dap.Adapter)
local function start_debugger(callback)
  if not files.save(target.filetypes) then
    return
  end
  -- mason puts no command for it on `$PATH`.
  local folder = vim.fs.joinpath(vim.env.MASON, "share", "local-lua-debugger-vscode")
  local script = vim.fs.joinpath(folder, "extension", "debugAdapter.js")
  if vim.fn.filereadable(script) == 0 then
    vim.notify("The Lua debugger isn't installed. `:MasonToolsInstall` installs it", vim.log.levels.WARN)
    return
  end
  -- Errors and what the program prints appear only there.
  require("dap").repl.open({ height = 15 }, "botright split")
  callback({
    type = "executable",
    command = "node",
    args = { script },
    enrich_config = function(config, on_config)
      -- Where the debugger finds the part of it that runs in Lua.
      on_config(vim.tbl_extend("keep", config, { extensionPath = folder }))
    end,
  })
end

---@type LazySpec
return {
  -- lazy.nvim merges this with the spec in `lua/plugins/debug/nvim-dap.lua`.
  "mfussenegger/nvim-dap",
  opts = {
    adapters = { ["lua-local"] = start_debugger },
    configurations = { lua = lua_debug.configurations },
  },
}
