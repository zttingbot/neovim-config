---smart-splits.nvim: move between and resize Neovim splits and tmux panes with the same keys.
---
---At the edge of Neovim, the move keys go to the neighbouring tmux pane
---instead. Searching `:FzfLua keymaps` for "split" lists the keys; the matching
---tmux bindings live in `~/.config/tmux/tmux.conf`.
---
---Since v3 the plugin only handles Neovim splits; talking to tmux is the job
---of a separate backend plugin. `:checkhealth smart-splits` shows which
---backend is in use.
---
---`:SmartCursorMoveLeft`, `:SmartResizeLeft` and similar commands do the same
---as the keys.
---@see https://github.com/mrjones2014/smart-splits.nvim
---@see :help smart-splits
---@see https://github.com/smart-splits-nvim/backend-tmux

---@param name string function of smart-splits.nvim
---@return function
local function splits(name)
  return function()
    require("smart-splits")[name]()
  end
end

---Normal mode only, so insert mode keeps `<C-k>` for typing special
---characters (digraphs, e.g. `<C-k>n?` → ñ).
---@type LazyKeysSpec[]
local KEYS = {
  -- Move
  { "<C-h>", splits("move_cursor_left"), desc = "Go to left split/pane" },
  { "<C-j>", splits("move_cursor_down"), desc = "Go to lower split/pane" },
  { "<C-k>", splits("move_cursor_up"), desc = "Go to upper split/pane" },
  -- Replaces Neovim's default, which clears the search highlight and redraws
  -- the screen. `<Esc>` clears the highlight instead (`lua/keymaps/core.lua`),
  -- and `:redraw!` redraws.
  { "<C-l>", splits("move_cursor_right"), desc = "Go to right split/pane" },

  -- Resize
  { "<A-h>", splits("resize_left"), desc = "Resize split left" },
  { "<A-j>", splits("resize_down"), desc = "Resize split down" },
  { "<A-k>", splits("resize_up"), desc = "Resize split up" },
  { "<A-l>", splits("resize_right"), desc = "Resize split right" },
}

---@type LazySpec
return {
  "mrjones2014/smart-splits.nvim",
  dependencies = { "smart-splits-nvim/backend-tmux" },
  -- Load at startup: the tmux backend sets the `@pane-is-vim` pane option when
  -- it loads, which is how tmux knows to pass `<C-h>`, `<C-j>`, ... through to
  -- Neovim instead of switching panes.
  lazy = false,
  keys = KEYS,
  opts = {
    -- v3 neither detects nor ships a backend. Without one, the keys stop at
    -- Neovim's edge and tmux never learns that this pane runs Neovim. Outside
    -- tmux that is the right behavior, and setting none there avoids the
    -- plugin's warning that no backend was detected.
    mux = { backend = vim.env.TMUX and "smart-splits-backend-tmux" },
  },
}
