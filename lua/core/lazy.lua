---Bootstrap and configure lazy.nvim.
---
---On first run, clones lazy.nvim into `stdpath("data")/lazy/lazy.nvim`, at the
---commit in `lazy-lock.json` like every other plugin, and exits if that fails.
---Then imports each category folder under `lua/plugins/`, one file per plugin.
---`:Lazy` opens the plugin manager window to install, update and check
---plugins.
---@see https://github.com/folke/lazy.nvim
---@see :help lazy.nvim.txt

-- Clone lazy.nvim on first run, so a new machine needs only this config.
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"
  local commit = vim.json.decode(table.concat(vim.fn.readfile(lockfile), "\n"))["lazy.nvim"].commit
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--no-checkout", lazyrepo, lazypath })
  if vim.v.shell_error == 0 then
    out = vim.fn.system({ "git", "-C", lazypath, "checkout", "--detach", commit })
  end
  if vim.v.shell_error ~= 0 then
    -- The next start would take an incomplete clone for a finished one.
    vim.fn.delete(lazypath, "rf")
    vim.api.nvim_echo({
      { "Failed to install lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
    }, true, {})
    -- Without a UI, as in CI, no key would ever come.
    if #vim.api.nvim_list_uis() > 0 then
      vim.api.nvim_echo({ { "\nPress any key to exit..." } }, true, {})
      vim.fn.getchar()
    end
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

---@type LazyConfig
local opts = {
  -- One import per category: lazy.nvim does not look inside subfolders of
  -- `lua/plugins/`, so each folder is listed here.
  spec = {
    { import = "plugins.colorscheme" },
    { import = "plugins.ui" },
    { import = "plugins.editor" },
    { import = "plugins.coding" },
    { import = "plugins.treesitter" },
    { import = "plugins.lsp" },
    { import = "plugins.debug" },
  },
  -- Colorscheme for the install window on first run. habamax ships with
  -- Neovim, so it works before catppuccin is installed.
  install = { colorscheme = { "catppuccin", "habamax" } },
  -- Check for plugin updates in the background, without a notification.
  -- `:Lazy` lists them.
  checker = { enabled = true, notify = false },
  change_detection = { notify = false },
  -- No plugin here needs luarocks. Turning it off also silences its
  -- `:checkhealth lazy` error.
  rocks = { enabled = false },
  -- Same border as 'winborder' (set in `lua/core/options.lua`), which
  -- lazy.nvim doesn't read.
  ui = { border = "single" },
  performance = {
    rtp = {
      -- Built-in runtime plugins this config doesn't use. Disabling them
      -- makes startup faster.
      disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
    },
  },
}

require("lazy").setup(opts)
