---oil.nvim: edit the filesystem like a buffer.
---
---Opens a directory as a normal buffer: create, rename, move and delete files
---by editing lines, then apply the changes with `:w`. Replaces netrw.
---Dotfiles are hidden; `g.` shows them. Press `g?` inside an oil buffer to
---list all its shortcuts.
---@see https://github.com/stevearc/oil.nvim
---@see :help oil

---Whether the current window is the split that `open_explorer()` made, and
---another normal (non-floating) window is left to take its place.
---@return boolean
local function in_explorer_split()
  local wins = vim.tbl_filter(function(win)
    return vim.api.nvim_win_get_config(win).relative == ""
  end, vim.api.nvim_tabpage_list_wins(0))
  return vim.w.oil_explorer == true and #wins > 1
end

---Open the current file's folder in a split on the right, instead of replacing
---the current buffer.
local function open_explorer()
  vim.cmd("botright vsplit")
  -- Mark the split so the functions below close only this window, not one oil
  -- took over with `:e .` or the one under a floating oil.
  vim.w.oil_explorer = true
  require("oil").open()
end

---Close oil. In the split that `open_explorer()` made, the split closes too;
---otherwise, as with `nvim .`, the previous buffer comes back.
local function close_explorer()
  if in_explorer_split() then
    vim.cmd.close()
  else
    require("oil.actions").close.callback()
  end
end

---Open the entry under the cursor. From the split that `open_explorer()` made,
---a file closes the split and opens in the window that is left, so it fills the
---screen; a directory, or a symlink to one, opens inside the split. Going
---through `oil.select` keeps its "Save changes?" prompt for unsaved edits.
local function open_entry()
  local oil = require("oil")
  local entry = oil.get_cursor_entry()
  -- `is_directory` is the check `oil.select` makes, so both agree on what opens
  -- inside the split.
  if not in_explorer_split() or not entry or require("oil.util").is_directory(entry) then
    return oil.select()
  end
  -- Closed by id: the current window may change before the callback.
  local explorer = vim.api.nvim_get_current_win()
  oil.select({
    ---@param bufnr integer
    handle_buffer_callback = function(bufnr)
      vim.api.nvim_win_close(explorer, false)
      vim.cmd.buffer(bufnr)
    end,
  })
end

---@type LazyKeysSpec[]
local KEYS = {
  { "-", open_explorer, desc = "Open file explorer" },
}

---Every key inside oil. Strings are oil's own actions (`:help oil-actions`).
---Its default keys for a horizontal split and refresh, `<C-h>` and `<C-l>`,
---would hide the ones that move between splits, so those two use other keys.
local BUFFER_KEYS = {
  ["<CR>"] = { open_entry, desc = "Open entry", mode = "n" },
  ["q"] = { close_explorer, desc = "Close oil", mode = "n" },
  ["-"] = { "actions.parent", mode = "n" },
  ["_"] = { "actions.open_cwd", mode = "n" },
  ["<C-s>"] = { "actions.select", opts = { vertical = true } },
  ["<C-x>"] = { "actions.select", opts = { horizontal = true } },
  ["<C-t>"] = { "actions.select", opts = { tab = true } },
  ["<C-p>"] = "actions.preview",
  ["<C-r>"] = "actions.refresh",
  -- Unlike `q`, keeps the split and brings back the previous buffer in it.
  ["<C-c>"] = { "actions.close", mode = "n" },
  ["`"] = { "actions.cd", mode = "n" },
  ["g~"] = { "actions.cd", opts = { scope = "tab" }, mode = "n" },
  ["gs"] = { "actions.change_sort", mode = "n" },
  ["gx"] = "actions.open_external",
  ["g."] = { "actions.toggle_hidden", mode = "n" },
  ["g\\"] = { "actions.toggle_trash", mode = "n" },
  ["g?"] = { "actions.show_help", mode = "n" },
}

---@type LazySpec
return {
  "stevearc/oil.nvim",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  -- Load at startup so it can take over directory buffers (`nvim .`,
  -- `:e dir/`) before netrw does.
  lazy = false,
  keys = KEYS,
  opts = {
    -- Don't ask for confirmation when the only changes are new files or
    -- folders.
    skip_confirm_for_simple_edits = true,
    -- Merged over oil's defaults, such as `signcolumn = "no"` and
    -- `conceallevel = 3`.
    win_options = {
      number = false,
      relativenumber = false,
      -- The cursor line is the only indicator of the selected entry.
      cursorline = true,
    },
    use_default_keymaps = false,
    keymaps = BUFFER_KEYS,
  },
}
