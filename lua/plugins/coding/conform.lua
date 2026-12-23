---conform.nvim: run code formatters on the current buffer.
---
---Calls an external formatter (stylua, prettier, ...) for the buffer's
---filetype and applies the result as a minimal diff, so marks, folds and the
---cursor stay put. Filetypes without a formatter listed here fall back to
---their language server's formatting. Formatting is manual: nothing runs on
---save. `:ConformInfo` shows which formatters apply to the current buffer and
---whether they are installed.
---@see https://github.com/stevearc/conform.nvim
---@see :help conform

---@type LazySpec
return {
  "stevearc/conform.nvim",
  cmd = "ConformInfo",
  keys = {
    {
      "<leader>cf",
      function()
        require("conform").format({ async = true })
      end,
      -- In visual mode only the selected lines are formatted.
      mode = { "n", "x" },
      desc = "Format buffer or selection",
    },
  },
  opts = {
    -- Formatters are binaries conform runs, not plugins, so each one must be
    -- installed through mason: every formatter listed here must also be in
    -- `lua/config/tools.lua`, under `formatters`, or under `servers` when the
    -- tool also runs as a language server. gofmt is the exception: it comes
    -- with Go.
    formatters_by_ft = {
      -- Same layout as gopls, which can't format only a selection.
      go = { "gofmt" },
      -- StyLua reads `stylua.toml` at the config root.
      lua = { "stylua" },
      -- Ruff reads `ruff.toml` or `pyproject.toml` (`[tool.ruff]`) from the
      -- project.
      python = { "ruff_format" },
      -- shfmt follows the project's `.editorconfig`; without one, conform
      -- passes it the buffer's 'shiftwidth'. Bash scripts get the "sh" filetype
      -- too, so this entry covers them.
      sh = { "shfmt" },
      -- Web and data formats: prettier in a project with a Prettier config
      -- (see `formatters` below), the language server everywhere else.
      css = { "prettier" },
      html = { "prettier" },
      javascript = { "prettier" },
      javascriptreact = { "prettier" },
      json = { "prettier" },
      jsonc = { "prettier" },
      less = { "prettier" },
      markdown = { "prettier" },
      scss = { "prettier" },
      typescript = { "prettier" },
      typescriptreact = { "prettier" },
      yaml = { "prettier" },
    },
    formatters = {
      -- Only runs inside a project with a Prettier config (`.prettierrc`,
      -- `prettier.config.js`, ... or a "prettier" key in `package.json`).
      -- Elsewhere it counts as unavailable, so `lsp_format` below falls back to
      -- the language server. It runs the project's own prettier from
      -- `node_modules` when installed, matching its CI.
      prettier = { require_cwd = true },
    },
    default_format_opts = {
      -- When no formatter is listed for the filetype, ask the language server
      -- instead. Not every server can format; `:ConformInfo` shows what applies
      -- to the current buffer.
      lsp_format = "fallback",
    },
  },
}
