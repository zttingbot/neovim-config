---Debug plugins: running and stepping through programs.
---
---Each plugin in this folder has its own file returning a single spec;
---lazy.nvim loads them all through the "plugins.debug" import in
---`lua/core/lazy.lua`. `lua/langs/engine/debug.lua` explains what these
---plugins do and what is left to `lua/langs/`.
---@see :help lazy.nvim.txt

---@type LazySpec
return {}
