---nvim-treesitter-textobjects: text objects and motions from the syntax tree.
---
---Adds functions, classes and parameters as text objects (`daf`, `vic`,
---`cia`), motions between functions (`]f`, `[f`) and swapping of parameters.
---`:omap` lists its text objects and motions.
---Uses the `main` branch, which matches nvim-treesitter's `main`.
---@see https://github.com/nvim-treesitter/nvim-treesitter-textobjects/tree/main

local SELECT = { "x", "o" }
local MOVE = { "n", "x", "o" }

---@param query string capture name, e.g. "@function.outer"
---@return function
local function select_object(query)
  return function()
    require("nvim-treesitter-textobjects.select").select_textobject(query, "textobjects")
  end
end

---@param where "next_start"|"previous_start"|"next_end"|"previous_end"
---@param query string
---@return function
local function go_to(where, query)
  return function()
    require("nvim-treesitter-textobjects.move")["goto_" .. where](query, "textobjects")
  end
end

---@param which "next"|"previous"
---@param query string
---@return function
local function swap_with(which, query)
  return function()
    require("nvim-treesitter-textobjects.swap")["swap_" .. which](query)
  end
end

---@type LazyKeysSpec[]
local KEYS = {
  { "af", select_object("@function.outer"), mode = SELECT, desc = "Around function" },
  { "if", select_object("@function.inner"), mode = SELECT, desc = "Inside function" },
  { "ac", select_object("@class.outer"), mode = SELECT, desc = "Around class" },
  { "ic", select_object("@class.inner"), mode = SELECT, desc = "Inside class" },
  { "aa", select_object("@parameter.outer"), mode = SELECT, desc = "Around parameter" },
  { "ia", select_object("@parameter.inner"), mode = SELECT, desc = "Inside parameter" },
  -- `]c` and `]a` are left alone: Neovim uses them for diff hunks and the
  -- argument list.
  { "]f", go_to("next_start", "@function.outer"), mode = MOVE, desc = "Next function start" },
  { "[f", go_to("previous_start", "@function.outer"), mode = MOVE, desc = "Previous function start" },
  { "]F", go_to("next_end", "@function.outer"), mode = MOVE, desc = "Next function end" },
  { "[F", go_to("previous_end", "@function.outer"), mode = MOVE, desc = "Previous function end" },
  { "<leader>a", swap_with("next", "@parameter.inner"), desc = "Swap parameter with next" },
  { "<leader>A", swap_with("previous", "@parameter.inner"), desc = "Swap parameter with previous" },
}

---@type LazySpec
return {
  "nvim-treesitter/nvim-treesitter-textobjects",
  branch = "main",
  keys = KEYS,
  opts = {
    -- Jump forward to the next text object when the cursor isn't inside one
    -- (e.g. `vif` before a function selects that function).
    select = { lookahead = true },
  },
}
