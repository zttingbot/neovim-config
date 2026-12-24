---Starts busted. A script to run, not a module to load.
---
---The `busted` command that LuaRocks installs always uses the Lua it was
---installed for, and `lua/lang/lua/interpreter.lua` may choose another.

if vim then
  -- A plugin's tests load its modules as if it were installed.
  vim.opt.runtimepath:prepend(vim.fn.getcwd())
end

require("busted.runner")({ standalone = false })
