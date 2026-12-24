---blink.cmp: completion menu.
---
---Shows completions from LSP servers, file paths, snippets and words in open
---buffers as you type. On Neovim 0.11+ it tells servers what it supports by
---itself, so no LSP setup is needed. Snippets expand with Neovim's built-in
---`vim.snippet`; friendly-snippets supplies them for common languages.
---`:imap` lists its keys once insert mode has started.
---@see https://github.com/saghen/blink.cmp
---@see https://cmp.saghen.dev

---Strings are blink.cmp's own actions, tried in order. "fallback" is what the
---key does without blink.
local KEYS = {
  preset = "none",
  ["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
  ["<C-n>"] = { "select_next", "fallback_to_mappings" },
  ["<C-p>"] = { "select_prev", "fallback_to_mappings" },
  ["<Down>"] = { "select_next", "fallback" },
  ["<Up>"] = { "select_prev", "fallback" },
  ["<C-y>"] = { "select_and_accept", "fallback" },
  ["<C-e>"] = { "cancel", "fallback" },
  ["<C-f>"] = { "scroll_documentation_down", "fallback" },
  ["<C-b>"] = { "scroll_documentation_up", "fallback" },
  ["<Tab>"] = { "snippet_forward", "fallback" },
  ["<S-Tab>"] = { "snippet_backward", "fallback" },
  -- blink's usual key for the signature popup, `<C-k>`, is left out: Vim
  -- uses it to type special characters (`<C-k>n?` → ñ). The popup opens
  -- by itself while typing arguments, and `<C-s>` opens it too.
}

---@type LazySpec
return {
  "saghen/blink.cmp",
  dependencies = { "rafamadriz/friendly-snippets" },
  -- Release tags download a prebuilt Rust fuzzy matcher; the main branch has
  -- to be compiled with cargo.
  version = "1.*",
  event = "InsertEnter",
  ---@module "blink.cmp"
  ---@type blink.cmp.Config
  opts = {
    keymap = KEYS,
    -- blink loads on the first insert, so its command-line keys would replace
    -- Neovim's only from then on.
    cmdline = { enabled = false },
    completion = {
      documentation = { auto_show = true, auto_show_delay_ms = 200 },
    },
    signature = { enabled = true },
    sources = {
      default = { "lazydev", "lsp", "path", "snippets", "buffer" },
      -- Only for sources that aren't built into blink.
      providers = {
        -- Module and plugin names inside `require("...")`, in Lua files. Ranked
        -- above lua_ls's completions, so they come first.
        lazydev = { name = "LazyDev", module = "lazydev.integrations.blink", score_offset = 100 },
      },
    },
  },
}
