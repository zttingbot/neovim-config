---nvim-lspconfig: default server configs, enabled from the list in `lua/core/tools.lua`.
---
---Neovim 0.12 has a built-in LSP client (`vim.lsp.config`, `vim.lsp.enable`).
---nvim-lspconfig only ships default configs as `lsp/<server>.lua` (command,
---filetypes, root markers), so it needs no `setup()`. This spec enables the
---servers listed in `lua/core/tools.lua`; mason-tool-installer installs the
---same list.
---
---The servers are enabled here, not by mason-lspconfig's `automatic_enable`:
---that loads mason's package registry to find the installed servers, which
---added about 80 ms to every startup. A fixed list costs about 15 ms. Tools
---that are both a formatter and a server (e.g. stylua) are never started as
---servers unless they are in the servers list.
---
---Most keymaps are Neovim's defaults (`:help lsp-defaults`). `:nmap <buffer>`
---also lists the ones added here. `:checkhealth vim.lsp` shows which servers are
---attached. A buffer opened before its server was installed has none until `:e`
---reopens it.
---@see https://github.com/neovim/nvim-lspconfig
---@see :help lsp

local tools = require("core.tools")

---Also adds and removes imports in some languages, which formatting
---(`<leader>cf`) never does.
local function organize_imports()
  vim.lsp.buf.code_action({
    context = { only = { "source.organizeImports" }, diagnostics = {} },
    apply = true,
  })
end

---Only in buffers with a language server, because they do nothing without one.
---@type LazyKeysSpec[]
local KEYS = {
  { "<leader>co", organize_imports, desc = "Organize imports" },
}

---@type LazySpec
return {
  "neovim/nvim-lspconfig",
  -- mason's `setup()` puts its `bin/` on `$PATH`, which must happen before a
  -- server starts.
  dependencies = { "mason-org/mason.nvim" },
  -- Not an option of the plugin: `config` below calls it, and the test for
  -- duplicate keys reads it.
  opts = {
    on_attach = function(bufnr)
      for _, key in ipairs(KEYS) do
        vim.keymap.set(key.mode or "n", key[1], key[2], { buffer = bufnr, desc = key.desc })
      end
    end,
  },
  ---Enable every listed server, and map the keys when one attaches. A server
  ---starts when a buffer of one of its filetypes opens.
  config = function(_, opts)
    vim.api.nvim_create_autocmd("LspAttach", {
      group = vim.api.nvim_create_augroup("user_lsp", { clear = true }),
      desc = "Map the LSP keys",
      ---@param args vim.api.keyset.create_autocmd.callback_args
      callback = function(args)
        opts.on_attach(args.buf)
      end,
    })
    vim.lsp.enable(tools.servers)
  end,
}
