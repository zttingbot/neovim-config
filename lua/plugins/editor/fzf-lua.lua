---fzf-lua: fuzzy finder for files, text, buffers and more.
---
---A Lua front end to the fzf binary. Uses ripgrep and fd when they are
---installed and falls back to grep and find when they are not. `:FzfLua` with
---no arguments lists every picker, and `:nmap <leader>f` most of its keys.
---@see https://github.com/ibhagwan/fzf-lua
---@see :help fzf-lua

---@type LazyKeysSpec[]
local KEYS = {
  { "<leader>ff", "<cmd>FzfLua files<CR>", desc = "Find files" },
  { "<leader>fg", "<cmd>FzfLua live_grep<CR>", desc = "Grep project" },
  { "<leader>fw", "<cmd>FzfLua grep_cword<CR>", desc = "Grep word under cursor" },
  { "<leader>fw", "<cmd>FzfLua grep_visual<CR>", mode = "x", desc = "Grep selection" },
  { "<leader>fb", "<cmd>FzfLua buffers<CR>", desc = "Find buffers" },
  { "<leader>fr", "<cmd>FzfLua oldfiles<CR>", desc = "Recent files" },
  { "<leader>fh", "<cmd>FzfLua helptags<CR>", desc = "Help tags" },
  { "<leader>fk", "<cmd>FzfLua keymaps<CR>", desc = "Keymaps" },
  { "<leader>fd", "<cmd>FzfLua diagnostics_document<CR>", desc = "Buffer diagnostics" },
  { "<leader>f.", "<cmd>FzfLua resume<CR>", desc = "Resume last picker" },
  { "<leader>/", "<cmd>FzfLua lgrep_curbuf<CR>", desc = "Grep current buffer" },
}

---@type LazySpec
return {
  "ibhagwan/fzf-lua",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  cmd = "FzfLua",
  keys = KEYS,
  opts = {
    winopts = {
      -- Same border as 'winborder', which fzf-lua doesn't read.
      border = "single",
      -- The preview has its own border setting (default "rounded"), so it has
      -- to be set separately to match the picker.
      preview = { border = "single" },
    },
  },
}
