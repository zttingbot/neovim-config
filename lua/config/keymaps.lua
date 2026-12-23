---Plugin-independent keymaps.
---
---Plugin mappings belong in each spec's `keys` field, in
---`lua/plugins/<category>/*.lua`, so lazy.nvim loads the plugin on first use.

---@see vim.keymap.set
local map = vim.keymap.set

map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })

-- Formatting (`<leader>cf`) never adds or removes imports.
map("n", "<leader>co", function()
  vim.lsp.buf.code_action({
    context = { only = { "source.organizeImports" }, diagnostics = {} },
    apply = true,
  })
end, { desc = "Organize imports" })
