---What the keys in `lua/keymaps/lang.lua` do with a language and its target.
---A language's own keys use `start()`.
---
---`lua/langs/init.lua` explains the fields of a language, finds the target and
---only maps the keys whose fields the language has.

local command = require("langs.command")
local coverage = require("langs.coverage")

local M = {}

---Arguments last given to a program, by language, to offer again at the prompt.
---@type table<string, string>
local last_arguments = {}

---@param language user.langs.Language
---@param target user.langs.Target
---@param args string[]
---@param title? string
---@param extra? table more fields of the command
function M.start(language, target, args, title, extra)
  command.start(vim.tbl_extend("force", {
    language = language,
    args = args,
    cwd = target.cwd,
    title = title or table.concat(args, " "),
    program = args[1],
  }, extra or {}))
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.build(language, target)
  M.start(language, target, language.build(target))
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.run(language, target)
  M.start(language, target, language.run(target))
end

---Asks for arguments, written as in a shell.
---@param language user.langs.Language
---@param target user.langs.Target
function M.run_with_arguments(language, target)
  local default = last_arguments[language.name]
  vim.ui.input({ prompt = "Arguments: ", default = default }, function(input)
    if not input then
      return
    end
    last_arguments[language.name] = input
    local args, title = language.run(target)
    title = ("%s %s"):format(title or table.concat(args, " "), input)
    local shell = vim.list_extend({ "sh", "-c", 'exec "$0" "$@" ' .. input }, args)
    M.start(language, target, shell, title, { program = args[1] })
  end)
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.test(language, target)
  M.start(language, target, language.test(target, {}))
end

---Runs the same tests as `test`, then marks the lines they ran and missed.
---@param language user.langs.Language
---@param target user.langs.Target
function M.cover(language, target)
  local args, title = language.test(target, language.coverage.args)
  M.start(language, target, args, title, {
    env = language.coverage.env,
    -- A replaced run may leave a report that nothing read, and this one may
    -- fail before it writes its own.
    on_start = language.coverage.clear,
    -- Failing tests still measure coverage.
    on_exit = function(started)
      local lines = language.coverage.read(target)
      if lines then
        coverage.show(lines, started)
      end
    end,
  })
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.debug(language, target)
  language.debug(target)
end

return M
