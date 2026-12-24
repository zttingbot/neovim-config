---gopls overrides, merged over nvim-lspconfig's `lsp/gopls.lua`.
---
---Completion, static analysis and module discovery work with gopls's defaults:
---it finds the module or `go.work` workspace of each open file by itself.
---@see :help lsp-config
---@see https://go.dev/gopls/settings

---@type vim.lsp.Config
return {
  settings = {
    gopls = {
      -- Neovim doesn't watch files for servers on Linux, so let gopls do it.
      -- Otherwise code changed outside the editor (`git checkout`, `go get`,
      -- generated files) shows up as undefined.
      fileWatcher = "fsnotify",
    },
  },
}
