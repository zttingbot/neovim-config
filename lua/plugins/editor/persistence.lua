---persistence.nvim: save and restore the open files and splits of a project.
---
---When Neovim exits, the open buffers, splits and tabs (a session) are saved
---for the current directory, and inside a git repository for the current
---branch too. Nothing is restored by itself: start Neovim in the same
---directory and press `<leader>qs`. That brings a project back after a reboot,
---where Neovim would otherwise start empty. `:nmap <leader>q` lists its keys.
---
---Sessions are stored under `stdpath("state")/sessions`, not in the project.
---What a session includes is set by 'sessionoptions' in
---`lua/core/options.lua`.
---@see https://github.com/folke/persistence.nvim
---@see :help persistence.nvim.txt

---@param name string function of persistence.nvim
---@param opts? table
---@return function
local function persistence(name, opts)
  return function()
    require("persistence")[name](opts)
  end
end

---@type LazyKeysSpec[]
local KEYS = {
  { "<leader>qs", persistence("load"), desc = "Restore session" },
  { "<leader>qS", persistence("select"), desc = "Select session" },
  -- The one saved most recently, whatever its directory.
  { "<leader>ql", persistence("load", { last = true }), desc = "Restore last session" },
  -- For after opening files that don't belong to the project. The session saved
  -- before stays as it is.
  { "<leader>qd", persistence("stop"), desc = "Don't save session on exit" },
}

---@type LazySpec
return {
  "folke/persistence.nvim",
  event = { "BufReadPre", "BufNewFile" },
  keys = KEYS,
  -- Empty on purpose: the defaults are used, but `setup()` must run to save
  -- on exit.
  opts = {},
}
