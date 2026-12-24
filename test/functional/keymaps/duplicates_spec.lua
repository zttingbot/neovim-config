---No two plugins, nor `lua/keymaps/`, claim the same key: the last one would win
---without a warning.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("keymaps", function()
  t.before_each(config.start)

  t.it("claim each key once", function()
    local result = n.exec_lua(function(config_dir)
      local seen, duplicates = {}, {}

      local function claim(keys)
        for _, key in ipairs(keys) do
          local lhs = key[1]:gsub("<[Ll]eader>", vim.g.mapleader):gsub("<[Ll]ocal[Ll]eader>", vim.g.maplocalleader)
          local modes = key.mode or "n"
          for _, mode in ipairs(type(modes) == "table" and modes or { modes }) do
            local id = mode .. " " .. vim.keycode(lhs)
            if seen[id] then
              table.insert(duplicates, ("%s: %s, %s"):format(id, seen[id], key.desc))
            end
            seen[id] = key.desc
          end
        end
      end

      claim(dofile(config_dir .. "/lua/keymaps/core.lua"))
      -- Specs that map their keys in `on_attach` pass them here instead.
      require("keymaps").map = claim
      -- Keys in a plugin's own option are left out: they are tables indexed by
      -- key, where Lua keeps only one entry for each.
      for _, path in ipairs(vim.fn.glob(config_dir .. "/lua/plugins/*/*.lua", true, true)) do
        local spec = dofile(path)
        claim(spec.keys or {})
        if type(spec.opts) == "table" and spec.opts.on_attach then
          spec.opts.on_attach(0)
        end
      end
      return { duplicates = duplicates, found = next(seen) ~= nil }
    end, vim.fn.getcwd())
    t.eq(true, result.found)
    t.eq({}, result.duplicates)
  end)
end)
