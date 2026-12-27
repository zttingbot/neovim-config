---gitsigns.nvim: git change signs in the sign column, plus hunk actions.
---
---Marks added, changed and deleted lines against the index, and lets you jump
---between hunks, stage or reset them, preview the diff and blame a line
---without leaving the buffer. In a file inside a git repository,
---`:nmap <leader>h` lists most of its keys.
---@see https://github.com/lewis6991/gitsigns.nvim
---@see :help gitsigns

---@param name string function of gitsigns.nvim
---@param ... any its arguments
---@return function
local function gitsigns(name, ...)
  local args = { ... }
  return function()
    require("gitsigns")[name](unpack(args))
  end
end

---@param name string function of gitsigns.nvim that takes a range of lines
---@return function
local function on_selection(name)
  return function()
    require("gitsigns")[name]({ vim.fn.line("."), vim.fn.line("v") })
  end
end

---@param key string
---@param direction "next"|"prev"
---@return function
local function go_to_hunk(key, direction)
  return function()
    -- In a diff window, such as the ones `<leader>hd` opens, the key keeps
    -- Vim's own meaning.
    if vim.wo.diff then
      vim.cmd.normal({ key, bang = true })
    else
      require("gitsigns").nav_hunk(direction)
    end
  end
end

---Only in buffers gitsigns attached to: files inside a git repository.
---@type LazyKeysSpec[]
local KEYS = {
  { "]c", go_to_hunk("]c", "next"), desc = "Next hunk" },
  { "[c", go_to_hunk("[c", "prev"), desc = "Previous hunk" },
  { "ih", gitsigns("select_hunk"), mode = { "o", "x" }, desc = "Select hunk" },

  -- Press the key again on a staged hunk to unstage it.
  { "<leader>hs", gitsigns("stage_hunk"), desc = "Stage hunk" },
  { "<leader>hs", on_selection("stage_hunk"), mode = "x", desc = "Stage selected lines" },
  { "<leader>hS", gitsigns("stage_buffer"), desc = "Stage buffer" },
  -- Goes back to the staged version. `u` undoes a reset.
  { "<leader>hr", gitsigns("reset_hunk"), desc = "Reset hunk" },
  { "<leader>hr", on_selection("reset_hunk"), mode = "x", desc = "Reset selected lines" },
  { "<leader>hR", gitsigns("reset_buffer"), desc = "Reset buffer" },

  -- Press the key again to jump into the popup. Move the cursor away, or
  -- press `q` inside it, to close it.
  { "<leader>hp", gitsigns("preview_hunk"), desc = "Preview hunk" },
  -- Stays until the cursor moves.
  { "<leader>hi", gitsigns("preview_hunk_inline"), desc = "Preview hunk inline" },
  { "<leader>hb", gitsigns("blame_line", { full = true }), desc = "Blame line" },
  { "<leader>hB", gitsigns("toggle_current_line_blame"), desc = "Toggle line blame" },
  -- Close a diff with `:q` in the other window.
  { "<leader>hd", gitsigns("diffthis"), desc = "Diff against index" },
  -- The last commit plus anything uncommitted.
  { "<leader>hD", gitsigns("diffthis", "~"), desc = "Diff against HEAD~1" },
  { "<leader>hq", gitsigns("setqflist"), desc = "Hunks to quickfix" },
  { "<leader>hQ", gitsigns("setqflist", "all"), desc = "Repo hunks to quickfix" },
}

---@type LazySpec
return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPre", "BufNewFile" },
  opts = {
    on_attach = function(bufnr)
      for _, key in ipairs(KEYS) do
        vim.keymap.set(key.mode or "n", key[1], key[2], { buffer = bufnr, desc = key.desc })
      end
    end,
  },
}
