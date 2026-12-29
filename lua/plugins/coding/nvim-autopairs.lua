---nvim-autopairs: insert the closing bracket or quote as you type the opening one.
---
---Typing ( [ { " ' ` inserts its pair, and typing the closing character steps
---over it instead of adding another. Brackets after an accepted function
---completion come from the completion menu, not from this plugin. `:imap` lists
---its other keys once insert mode has started.
---@see https://github.com/windwp/nvim-autopairs
---@see :help nvim-autopairs

---@return string
local function delete_pair()
  return require("nvim-autopairs").autopairs_bs()
end

---Whether the buffer has indent rules for a new line at the cursor.
---@return boolean
local function has_indent_rules()
  if vim.bo.indentexpr ~= "" or vim.bo.cindent then
    return true
  end
  -- 'smartindent' only has rules for braces.
  local col = vim.api.nvim_win_get_cursor(0)[2]
  return vim.bo.smartindent and vim.api.nvim_get_current_line():sub(col, col) == "{"
end

---After a new line, the plugin reindents the closing character. Without indent
---rules, Neovim would indent it as C code, which puts a `)` two levels too
---deep. So skip that step there, and it keeps the indent of the line above.
---@return string
local function open_block()
  local keys = require("nvim-autopairs").completion_confirm()
  if not has_indent_rules() then
    keys = keys:gsub(vim.pesc(vim.keycode("<Cmd>normal! ====<CR>")), "")
  end
  return keys
end

---`replace_keycodes` is off because the functions return keys already encoded.
---@type LazyKeysSpec[]
local KEYS = {
  -- Between a pair: delete both characters, or open an indented block.
  { "<BS>", delete_pair, mode = "i", expr = true, replace_keycodes = false, desc = "Delete pair" },
  { "<CR>", open_block, mode = "i", expr = true, replace_keycodes = false, desc = "Open block" },
  -- Right after an opening character: pick where to put its closing one (end of
  -- the next word, expression, ...) to wrap existing text. Press the letter
  -- shown at that place, or `$` for the end of the line.
  { "<M-e>", "<Esc>l<cmd>lua require('nvim-autopairs.fastwrap').show()<CR>", mode = "i", desc = "Fast wrap" },
}

---@type LazySpec
return {
  "windwp/nvim-autopairs",
  event = "InsertEnter",
  keys = KEYS,
  opts = {
    -- Use the syntax tree to decide when to pair, e.g. no extra quote when
    -- typing one inside a string.
    check_ts = true,
    -- Off: `KEYS` maps them.
    fast_wrap = { map = false },
    map_bs = false,
    map_cr = false,
  },
}
