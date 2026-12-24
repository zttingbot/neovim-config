---Core editor options, no plugin dependencies.
---
---Loaded first from `init.lua`: leaders are set here because lazy.nvim reads
---them when it registers plugin keymaps.
---@see :help option-list

-- Leader keys -----------------------------------------------------------------

-- Easy to reach, and in normal mode Space only moves right, like `l`.
vim.g.mapleader = " "

-- For keys that exist only in some filetypes.
vim.g.maplocalleader = "\\"

local opt = vim.opt

-- UI --------------------------------------------------------------------------

-- Together these show the real number on the cursor line, to find a line named
-- in an error, and distances on the others, for counts like `5j` or `3dd`.
opt.number = true
opt.relativenumber = true

-- Easy to find after a jump or when switching between windows.
opt.cursorline = true

-- Otherwise the text shifts sideways as signs come and go.
opt.signcolumn = "yes"

-- The statusline already shows the mode.
opt.showmode = false

-- Most modern colorschemes need 24-bit colors to look right.
opt.termguicolors = true

-- Wrap long lines between words, not in the middle of one.
opt.linebreak = true

-- Otherwise a wrapped line looks like a new, unindented one.
opt.breakindent = true

-- Keep some context visible instead of editing at the window edge.
opt.scrolloff = 8

-- Editing ---------------------------------------------------------------------

-- Also in the command line, which the default leaves out.
opt.mouse = "a"

-- Share yanked text with other apps. On Linux this needs wl-clipboard (Wayland)
-- or xclip/xsel (X11). See `:checkhealth provider`.
opt.clipboard = "unnamedplus"

-- Spaces look the same in every editor and diff.
opt.expandtab = true

-- Matches `indent_width` in `stylua.toml`, so Lua typed here is already
-- indented the way StyLua writes it.
opt.shiftwidth = 2

-- Same as 'shiftwidth', so files that contain tabs line up with the rest.
opt.tabstop = 2

-- Lets a block selection (`<C-v>`) stay a full rectangle when some of its lines
-- are shorter.
opt.virtualedit = "block"

-- Undo still works after closing and reopening a file.
opt.undofile = true

-- Folding ---------------------------------------------------------------------

-- Folds come from treesitter where a parser exists (set per buffer in
-- `lua/plugins/treesitter/nvim-treesitter.lua`). These options only control how
-- they start and look.

-- Start with all folds open: deeper than any real nesting.
opt.foldlevel = 99
opt.foldlevelstart = 99

-- Show the first line of a closed fold with its syntax highlighting, instead of
-- "+-- 12 lines: ...".
opt.foldtext = ""

-- Search ----------------------------------------------------------------------

-- Together these ignore case until the typed pattern has an uppercase letter:
-- `/foo` also finds `Foo`, but `/Foo` finds only `Foo`.
opt.ignorecase = true
opt.smartcase = true

-- Windows ---------------------------------------------------------------------

-- Keep the current window in place: new ones open on the right or below.
opt.splitright = true
opt.splitbelow = true

-- Thin lines, so floating windows stand out from the text under them. Plugins
-- that don't read this option set the same border in their own specs.
opt.winborder = "single"

-- Sessions --------------------------------------------------------------------

-- What `lua/plugins/editor/persistence.lua` and `:mksession` save. Neovim's
-- default minus two words:
--   blank     windows whose buffer can't be reopened, e.g. the quickfix list
--             or a file explorer, would come back as empty windows
--   terminal  a terminal window would rerun its command on restore: a new
--             shell, or a one-off command such as `git push` run again
opt.sessionoptions = { "buffers", "curdir", "folds", "help", "tabpages", "winsize" }

-- Providers -------------------------------------------------------------------

-- No plugin here is written in these languages. Without this, Neovim looks for
-- each provider and `:checkhealth vim.provider` warns that it is missing.
-- Editing these languages is unaffected.
for _, provider in ipairs({ "node", "perl", "python3", "ruby" }) do
  vim.g["loaded_" .. provider .. "_provider"] = 0
end

-- Performance -----------------------------------------------------------------

-- Milliseconds without typing before features that wait for a pause react. The
-- default, 4000, feels slow.
opt.updatetime = 250
