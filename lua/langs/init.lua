---Language commands: the same keys build, run, serve, test and debug the
---current file in every language, with the project's own tools.
---
---Languages differ in what they run, not in what happens around it: saving,
---showing the output, listing the errors. So that part exists once, in
---`lua/langs/engine/`, and knows no language. `lua/langs/config/` says what
---each language runs, apart from `lua/langs/adapters/`, which has the details
---of how, because the first is what changes often.
---
---An adapter only returns values: it may read files, but it never saves, asks,
---warns or starts anything. So the same file and cursor always give the same
---command.
---
---The keys are attached from `after/ftplugin/` because Neovim's own filetype
---files run later than `ftplugin/` here and would overwrite `b:undo_ftplugin`.

local keymaps = require("langs.keymaps")
local actions = require("langs.engine.actions")
local resolver = require("langs.engine.resolver")

local M = { debug = require("langs.engine.debug") }

---Map a key in the current buffer until its filetype changes.
---@param lhs string
---@param rhs function
---@param desc string
local function map(lhs, rhs, desc)
  vim.keymap.set("n", lhs, rhs, { buffer = true, desc = desc })
  -- `exe` because `:nunmap` would take a `|` added after it as part of the key.
  vim.b.undo_ftplugin = (vim.b.undo_ftplugin or "") .. ("\n silent! exe 'nunmap <buffer> %s'"):format(lhs)
end

---Map a key that acts on a scope, if the language has a word for it.
---@param language user.langs.Language
---@param key user.langs.Key|user.langs.OwnKey
---@param action fun(target: user.langs.Target)
local function map_scoped(language, key, action)
  local scope_name = language.scopes[key.scope]
  if not scope_name then
    return
  end
  map(key[1], function()
    local target = resolver.find_target(language, key.scope)
    if target then
      action(target)
    end
  end, key.desc:format(language.name, scope_name))
end

---@param language user.langs.Language
---@param needs? string
---@return boolean
local function has(language, needs)
  if needs == "coverage" then
    return vim.iter(language.test_tools or {}):any(function(tool)
      return tool.coverage ~= nil
    end)
  end
  return not needs or language[needs] ~= nil
end

---Map the keys for everything a language can do, in the current buffer.
---@param language user.langs.Language
function M.attach(language)
  for _, key in ipairs(keymaps) do
    local action = actions[key[2]]
    if has(language, key.needs) and key.scope then
      map_scoped(language, key, function(target)
        action(language, target)
      end)
    elseif has(language, key.needs) then
      map(key[1], function()
        action(language)
      end, key.desc)
    end
  end
  for _, key in ipairs(language.keys or {}) do
    map_scoped(language, key, function(target)
      actions.start(language, target, key[2])
    end)
  end
end

return M
