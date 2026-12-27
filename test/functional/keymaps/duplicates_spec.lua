---Keys that two plugins, or a plugin and the config itself, both claim.
---
---Neovim gives no warning: the last one to map the key wins.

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

      -- The core keymaps and specs with an `on_attach` map their keys directly.
      vim.keymap.set = function(mode, lhs, _, opts)
        claim({ { lhs, mode = mode, desc = opts.desc } })
      end
      dofile(config_dir .. "/lua/core/keymaps.lua")
      claim(dofile(config_dir .. "/lua/langs/keymaps.lua"))
      -- Keys in a plugin's own option are left out: they are tables indexed by
      -- key, where Lua keeps only one entry for each.
      for _, path in ipairs(vim.fn.glob(config_dir .. "/lua/plugins/*/*.lua", true, true)) do
        local spec = dofile(path)
        claim(spec.keys or {})
        if type(spec.opts) == "table" and spec.opts.on_attach then
          spec.opts.on_attach(0)
        end
      end
      -- Two languages may use the same key, because no buffer has both.
      local shared = seen
      local languages = vim.fn.glob(config_dir .. "/lua/langs/providers/*/init.lua", true, true)
      for _, path in ipairs(languages) do
        seen = vim.deepcopy(shared)
        claim(dofile(path).keys or {})
      end
      return { duplicates = duplicates, found = next(shared) ~= nil and #languages > 0 }
    end, vim.fn.getcwd())
    t.eq(true, result.found)
    t.eq({}, result.duplicates)
  end)
end)
