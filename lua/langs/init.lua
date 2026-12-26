---Language commands: what a language defines, and the keys it gets for that.
---
---Each language is a table that says what to run, such as the one in
---`lua/langs/providers/go/init.lua`. `attach()` maps the keys in `lua/keymaps/lang.lua`
---for everything the language can do, so the same key does the same job in all
---of them. `lua/langs/actions.lua` is what the keys do, and the files next to it
---run the commands.
---
---What only one language can do goes in its own `keys`. Add a field here only
---when shared code has to use it.
---
---Nothing here runs by itself: `after/ftplugin/<language>.lua` calls `attach()`
---in each buffer of that language. It is in `after/` because Neovim's own
---filetype files run later than `ftplugin/` here and would overwrite
---`b:undo_ftplugin`.

local KEYS = require("keymaps.lang")

local M = {}

---What a command acts on: what is under the cursor, the smallest part that runs
---on its own (a Go package, a Python file), or everything.
---@alias user.langs.Scope "cursor"|"unit"|"project"

---@class user.langs.Target
---@field cwd string where to run commands

---@class user.langs.Coverage
---@field args string[] added to the arguments of `test`
---@field env? table<string, string>
---@field clear fun() deletes what `read` reads
---@field read fun(target: user.langs.Target): user.langs.CoveredLines? nothing when the tests didn't measure any

---Functions that return arguments may also return a title, for when the
---arguments are hard to read.
---@class user.langs.Language
---@field name string
---@field filetypes string[] files to save before running anything
---@field scopes table<user.langs.Scope, string> what the language calls each scope it has
---@field target fun(scope: user.langs.Scope): user.langs.Target? warns when there is none
---@field parse_line fun(line: string, cwd: string): vim.quickfix.entry? place that a line of output names, given without colors and line ending
---@field explain? fun(lines: string[]): string? reason for a failure that the output doesn't make clear
---@field build? fun(target: user.langs.Target): string[], string?
---@field run? fun(target: user.langs.Target): string[], string?
---@field test? fun(target: user.langs.Target, extra: string[]): string[], string?
---@field coverage? user.langs.Coverage
---@field debug? fun(target: user.langs.Target)
---@field keys? user.langs.Key[] keys that only this language has

---@class user.langs.Key
---@field [1] string
---@field [2] function gets the language and, if the key has a scope, the target
---@field needs? "build"|"run"|"test"|"coverage"|"debug" field a language must have to get the key
---@field scope? user.langs.Scope
---@field desc string

---Map a key in the current buffer until its filetype changes.
---@param lhs string
---@param rhs function
---@param desc string
local function map(lhs, rhs, desc)
  vim.keymap.set("n", lhs, rhs, { buffer = true, desc = desc })
  -- `exe` because `:nunmap` would take a `|` added after it as part of the key.
  vim.b.undo_ftplugin = (vim.b.undo_ftplugin or "") .. ("\n silent! exe 'nunmap <buffer> %s'"):format(lhs)
end

---Map the keys for everything a language can do, in the current buffer.
---@param language user.langs.Language
function M.attach(language)
  for _, key in ipairs(vim.list_extend(vim.list_slice(KEYS), language.keys or {})) do
    local lhs, action, scope = key[1], key[2], key.scope
    if not scope then
      map(lhs, function()
        action(language)
      end, key.desc)
    elseif language.scopes[scope] and (not key.needs or language[key.needs]) then
      map(lhs, function()
        local target = language.target(scope)
        if target then
          action(language, target)
        end
      end, key.desc:format(language.name, language.scopes[scope]))
    end
  end
end

return M
