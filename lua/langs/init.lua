---Language commands: what a language defines, and the keys it gets for that.
---
---Each language is a table in `lua/langs/providers/<language>/init.lua` that
---says what to run. `attach()` maps the keys in `lua/langs/keymaps.lua` for
---everything the language can do, so the same key does the same job in all of
---them. The other files in this folder are the engine that does the work.
---
---The two sides don't load each other. The engine knows no language, and a
---language only returns values: it may read files, but it never saves, asks,
---warns or starts anything. So its answers depend only on what it is given, and
---every key works in the same order: find the target, save, get the command,
---run it, report the result.
---
---What only one language can do goes in its own `keys`. Add a field here only
---when shared code has to use it.
---
---Nothing here runs by itself: `after/ftplugin/<language>.lua` calls `attach()`
---in each buffer of that language. It is in `after/` because Neovim's own
---filetype files run later than `ftplugin/` here and would overwrite
---`b:undo_ftplugin`.

local KEYS = require("langs.keymaps")
local actions = require("langs.actions")
local context = require("langs.context")

local M = {}

---What a command acts on: what is under the cursor, the smallest part that runs
---on its own (a Go package, a Python file), or everything.
---@alias user.langs.Scope "cursor"|"unit"|"project"

---Where a key was pressed.
---@class user.langs.Context
---@field scope user.langs.Scope
---@field buf integer
---@field path string full path of the file
---@field node? TSNode what is at the cursor, for that scope in a language with a `parser`

---@class user.langs.Target
---@field cwd string where to run commands

---@class user.langs.Command
---@field args string[]
---@field cwd string
---@field env? table<string, string> added to Neovim's environment
---@field title? string for when the arguments are hard to read
---@field program? string what must be installed, if not the first argument

---@class user.langs.Coverage
---@field args fun(folder: string): string[] added to the arguments of `test`, to write a report in this folder
---@field env? fun(folder: string): table<string, string>
---@field read fun(target: user.langs.Target, folder: string): user.langs.CoveredLines? nothing when the tests didn't measure any

---Settings for nvim-dap, without the `type`, `request` and `name`.
---@class user.langs.Debug
---@field type string name of the adapter
---@field unit fun(target: user.langs.Target): table
---@field test fun(target: user.langs.Target): table

---Place that a line of output names. It has no text when the line has no
---message of its own, as in a traceback.
---@class user.langs.Place
---@field filename string
---@field lnum integer
---@field col? integer
---@field text? string

---@class user.langs.Language
---@field name string
---@field filetypes string[] files to save before running anything
---@field parser? string treesitter parser that finds what is at the cursor
---@field scopes table<user.langs.Scope, string> what the language calls each scope it has
---@field target fun(context: user.langs.Context): user.langs.Target?, string? or nothing and the reason
---@field parse_line fun(line: string, cwd: string): user.langs.Place?
---@field explain? fun(lines: string[]): string? reason for a failure that the output doesn't make clear
---@field build? fun(target: user.langs.Target): user.langs.Command
---@field run? fun(target: user.langs.Target): user.langs.Command
---@field test? fun(target: user.langs.Target, extra: string[]): user.langs.Command
---@field coverage? user.langs.Coverage
---@field debug? user.langs.Debug
---@field keys? user.langs.OwnKey[]

---@class user.langs.Key
---@field [1] string
---@field [2] string name of a function in `lua/langs/actions.lua`
---@field needs? "build"|"run"|"test"|"coverage"|"debug" field a language must have to get the key
---@field scope? user.langs.Scope
---@field desc string

---Key that only one language has.
---@class user.langs.OwnKey
---@field [1] string
---@field [2] fun(target: user.langs.Target): user.langs.Command
---@field scope user.langs.Scope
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
    local target = context.find_target(language, key.scope)
    if target then
      action(target)
    end
  end, key.desc:format(language.name, scope_name))
end

---Map the keys for everything a language can do, in the current buffer.
---@param language user.langs.Language
function M.attach(language)
  for _, key in ipairs(KEYS) do
    local action = actions[key[2]]
    if not key.scope then
      map(key[1], function()
        action(language)
      end, key.desc)
    elseif not key.needs or language[key.needs] then
      map_scoped(language, key, function(target)
        action(language, target)
      end)
    end
  end
  for _, key in ipairs(language.keys or {}) do
    map_scoped(language, key, function(target)
      actions.start(language, target, key[2])
    end)
  end
end

return M
