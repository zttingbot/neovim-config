---Treesitter plugins: parsers and everything built on the syntax tree.
---
---Each plugin in this folder has its own file returning a single spec;
---lazy.nvim loads them all through the "plugins.treesitter" import in
---`lua/core/lazy.lua`.
---@see :help lazy.nvim.txt

---@type LazySpec
return {}
