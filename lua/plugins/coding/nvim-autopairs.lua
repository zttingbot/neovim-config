---nvim-autopairs: insert the closing bracket or quote as you type the opening one.
---
---Typing ( [ { " ' ` inserts its pair, and typing the closing character steps
---over it instead of adding another. Brackets after an accepted function
---completion come from the completion menu, not from this plugin. `:imap` lists
---its other keys once insert mode has started.
---@see https://github.com/windwp/nvim-autopairs
---@see :help nvim-autopairs

---@param name string function of nvim-autopairs
---@return function
local function autopairs(name)
  return function()
    return require("nvim-autopairs")[name]()
  end
end

---`replace_keycodes` is off because the functions return keys already encoded.
---@type LazyKeysSpec[]
local KEYS = {
  -- Between a pair: delete both characters, or open an indented block.
  { "<BS>", autopairs("autopairs_bs"), mode = "i", expr = true, replace_keycodes = false, desc = "Delete pair" },
  { "<CR>", autopairs("completion_confirm"), mode = "i", expr = true, replace_keycodes = false, desc = "Open block" },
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
