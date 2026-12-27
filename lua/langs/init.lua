---Language commands: keys that build, run, serve, test and debug the current
---file. The rest of the config only uses what this file returns and the
---languages themselves, except `lua/plugins/debug/nvim-dap-python.lua`, which
---also needs the Python adapter to debug modules and find the interpreter.
---
---What to edit:
---
---  - `lua/langs/keymaps.lua` for the keys.
---  - `lua/langs/languages/` for what each language runs: its test tools,
---    development servers and own keys.
---
---The rest makes it work and rarely changes. `lua/langs/engine/` does the same
---for every language, and `lua/langs/adapters/` knows the details of each one,
---such as how to find a test in its code. When a key is pressed, in `engine/`:
---
---  1. `resolver.lua` finds what it acts on, such as the test at the cursor,
---     and which of the language's tools fit the project.
---  2. `actions.lua` does what the key says, with the command that the language
---     gives for that.
---  3. `runner.lua` saves, runs the command and reports the result. To debug,
---     `debug.lua` saves and starts nvim-dap instead.
---
---The engine knows no language, and an adapter only returns values: it may read
---files, but it never saves, asks, warns or starts anything. So its answers
---depend only on what it is given.
---
---To add a language:
---
---  - `lua/langs/languages/<language>.lua` returns its table. Only the fields
---    of `user.langs.Language` without a `?` are required.
---  - `lua/langs/adapters/<language>/` has the functions it needs. When its
---    projects use different test tools, each has a file in
---    `lua/langs/adapters/<language>/test/`.
---  - `after/ftplugin/<filetype>.lua` attaches the keys. It is in `after/`
---    because Neovim's own filetype files run later than `ftplugin/` here and
---    would overwrite `b:undo_ftplugin`.
---  - `lua/plugins/treesitter/nvim-treesitter.lua` installs its parser, which
---    finds the test at the cursor.
---  - `lua/core/tools.lua` installs its language server, formatter and
---    debugger. `lua/plugins/coding/conform.lua` chooses the formatter.
---  - `lua/plugins/debug/` adds its debugger to nvim-dap, with `debug` below.
---  - `test/functional/lang/languages_spec.lua` needs a sample of its code, and
---    then checks the rules above.

local KEYS = require("langs.keymaps")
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
  for _, key in ipairs(KEYS) do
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
