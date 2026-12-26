---Maps lists of keys that neither lazy.nvim nor a plugin's own option maps.
---
---A plugin's keys are in its spec. The other files in this folder only list
---the keys that belong to no plugin; `lua/langs/init.lua` maps those in
---`lua/keymaps/lang.lua`. Specs require this module, so it must never require
---them.
---@see :help lazy.nvim.txt

local M = {}

---@param keys LazyKeysSpec[] every field but `ft`
---@param bufnr? integer map them only in this buffer
function M.map(keys, bufnr)
  for _, key in ipairs(keys) do
    local opts = { buffer = bufnr }
    for name, value in pairs(key) do
      if type(name) == "string" and name ~= "mode" then
        opts[name] = value
      end
    end
    vim.keymap.set(key.mode or "n", key[1], key[2], opts)
  end
end

return M
