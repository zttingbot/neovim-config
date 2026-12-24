---Keys that need no plugin.

---Also adds and removes imports in some languages, which formatting
---(`<leader>cf`) never does.
local function organize_imports()
  vim.lsp.buf.code_action({
    context = { only = { "source.organizeImports" }, diagnostics = {} },
    apply = true,
  })
end

---@type LazyKeysSpec[]
return {
  { "<Esc>", "<cmd>nohlsearch<CR>", desc = "Clear search highlight" },
  { "<leader>co", organize_imports, desc = "Organize imports" },
}
