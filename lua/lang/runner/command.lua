---Runs a language's command, such as its tests, and handles the result.
---
---Saves the language's files, runs the command in the output split and, if it
---fails, puts the places its output names in the quickfix list.
---`lua/lang/actions.lua` starts it.

local files = require("lang.runner.files")
local output = require("lang.runner.output")
local quickfix = require("lang.runner.quickfix")

local M = {}

---@class user.lang.Command
---@field language user.lang.Language
---@field args string[]
---@field cwd string
---@field env? table<string, string>
---@field title string
---@field program string what must be installed to run it
---@field on_start? fun() called right before it starts, when the previous command has stopped
---@field on_exit? fun(started: { sec: integer, nsec: integer }) also called when the command failed

---Last command of each language, by name.
---@type table<string, user.lang.Command>
local last_commands = {}

---Save, then run a command. Only warns when its program is missing or a file
---can't be saved.
---@param command user.lang.Command
function M.start(command)
  if vim.fn.executable(command.program) == 0 then
    vim.notify(("Can't find `%s`"):format(command.program), vim.log.levels.WARN)
    return
  end
  local language = command.language
  if not files.save(language.filetypes) then
    return
  end
  last_commands[language.name] = command
  local started = vim.uv.clock_gettime("realtime")
  local opts = { cwd = command.cwd, env = command.env, on_start = command.on_start }
  output.run(language, command.args, opts, function(code, lines)
    local failed = code ~= 0
    local count = quickfix.update(language, failed and lines or {}, command.cwd, command.title)
    if failed then
      local reason = language.explain and language.explain(lines)
      local hint = reason and (": " .. reason)
        or count > 0 and (" (%d in quickfix, `]q` for the next)"):format(count)
        or ""
      vim.notify(command.title .. " failed" .. hint, vim.log.levels.WARN)
    end
    if command.on_exit then
      command.on_exit(started)
    end
  end)
end

---Run a language's last command again, where it was started.
---@param language user.lang.Language
function M.rerun(language)
  local last_command = last_commands[language.name]
  if last_command then
    M.start(last_command)
  else
    vim.notify("Nothing to rerun yet", vim.log.levels.WARN)
  end
end

return M
