---Keymaps for Neovim's own features, no plugin dependencies.
---
---Only keys that work in every buffer. Keys that need a language server are in
---`lua/plugins/lsp/lspconfig.lua`.
---@see :help vim.keymap.set()

vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })
