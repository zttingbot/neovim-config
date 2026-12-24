---nvim-surround: add, change and delete the pair around existing text.
---
---A pair (surround) is brackets, quotes, an HTML tag or a function call.
---Searching `:FzfLua keymaps` for "surround" lists its keys. With the cursor on
---`word`:
---
---    ysiw)          word    →  (word)
---    ysiw(          word    →  ( word )
---    cs)"           (word)  →  "word"
---    ds"            "word"  →  word
---    ysiwtb<CR>     word    →  <b>word</b>
---    ysiwflen<CR>   word    →  len(word)
---
---In visual mode `S` no longer deletes the selected lines to type over them;
---`c` still does that.
---@see https://github.com/kylechui/nvim-surround
---@see :help nvim-surround.usage

---@type LazyKeysSpec[]
local KEYS = {
  { "ys", "<Plug>(nvim-surround-normal)", desc = "Surround motion" },
  { "yss", "<Plug>(nvim-surround-normal-cur)", desc = "Surround line" },
  { "yS", "<Plug>(nvim-surround-normal-line)", desc = "Surround motion, on new lines" },
  { "ySS", "<Plug>(nvim-surround-normal-cur-line)", desc = "Surround line, on new lines" },
  { "ds", "<Plug>(nvim-surround-delete)", desc = "Delete surround" },
  { "cs", "<Plug>(nvim-surround-change)", desc = "Change surround" },
  { "cS", "<Plug>(nvim-surround-change-line)", desc = "Change surround, on new lines" },
  { "S", "<Plug>(nvim-surround-visual)", mode = "x", desc = "Surround selection" },
  { "gS", "<Plug>(nvim-surround-visual-line)", mode = "x", desc = "Surround selection, on new lines" },
  { "<C-g>s", "<Plug>(nvim-surround-insert)", mode = "i", desc = "Surround cursor" },
  { "<C-g>S", "<Plug>(nvim-surround-insert-line)", mode = "i", desc = "Surround cursor, on new lines" },
}

---@type LazySpec
return {
  "kylechui/nvim-surround",
  keys = KEYS,
  -- The plugin reads this when it loads, before its options.
  init = function()
    vim.g.nvim_surround_no_mappings = true
  end,
}
