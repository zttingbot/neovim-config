---Starts busted and saves the coverage it measured.
---
---A script to run, not a module to load. The `busted` command that LuaRocks
---installs always uses the Lua it was installed for, and
---`lua/lang/lua/interpreter.lua` may choose another.

if vim then
  -- A plugin's tests load its modules as if it were installed.
  vim.opt.runtimepath:prepend(vim.fn.getcwd())
end

-- When tests fail, busted may end with an error instead of exiting. Catch it,
-- so that coverage is still saved.
local ok, err = pcall(require("busted.runner"), { standalone = false })

-- LuaCov saves when Lua closes, which Neovim skips.
local luacov = package.loaded["luacov.runner"]
if luacov and luacov.initialized then
  luacov.shutdown()
end

if not ok then
  error(err, 0)
end
