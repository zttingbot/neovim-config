---`go.work` buffers: use Neovim's `go.mod` settings (tabs and `//` comments).
---
---Neovim has none for `go.work`, which has the same syntax.

vim.cmd.runtime("ftplugin/gomod.vim")
