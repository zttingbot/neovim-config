---Runs a language's command, such as its tests, and reports the result.
---
---Saves the language's files, runs the command in the output split and, if it
---fails, puts the places its output names in the quickfix list.

local files = require("langs.files")
local quickfix = require("langs.quickfix")
local sessions = require("langs.session")

local M = {}

---@param command user.langs.Command
---@return string
local function title_of(command)
  return command.title or table.concat(command.args, " ")
end

---The same command with more arguments, written as in a shell.
---@param command user.langs.Command
---@param input string
---@return user.langs.Command
function M.with_arguments(command, input)
  return vim.tbl_extend("force", command, {
    args = vim.list_extend({ "sh", "-c", 'exec "$0" "$@" ' .. input }, command.args),
    title = ("%s %s"):format(title_of(command), input),
    program = command.args[1],
  })
end

---@param language user.langs.Language
---@param command user.langs.Command
---@param result user.langs.Result
local function report(language, command, result)
  if result.status == "not started" then
    vim.notify(result.reason, vim.log.levels.WARN)
    return
  elseif result.status == "replaced" then
    return
  end
  local title = title_of(command)
  local failed = result.status == "failed"
  -- Without colors and line endings.
  local lines = failed
      and vim.tbl_map(function(line)
        return (line:gsub("\27%[[%d;]*m", ""):gsub("\r", ""))
      end, result.lines)
    or {}
  local count = quickfix.update(language, lines, command.cwd, title)
  if failed then
    local reason = language.explain and language.explain(lines)
    local hint = reason and (": " .. reason)
      or count > 0 and (" (%d in quickfix, `]q` for the next)"):format(count)
      or ""
    vim.notify(title .. " failed" .. hint, vim.log.levels.WARN)
  end
end

---Save, then run a command. Only warns when it can't start or a file can't be
---saved.
---@param language user.langs.Language
---@param plan fun(): user.langs.Command called after saving, because it may read the files
---@param hooks? { on_start?: fun(), on_end?: fun(result: user.langs.Result) }
function M.start(language, plan, hooks)
  if not files.save(language.filetypes) then
    return
  end
  hooks = hooks or {}
  local command = plan()
  sessions.run(sessions.of(language), {
    command = command,
    on_start = hooks.on_start,
    on_end = function(result)
      report(language, command, result)
      if hooks.on_end then
        hooks.on_end(result)
      end
    end,
  })
end

---Run a language's last command again, where it was started.
---@param language user.langs.Language
function M.rerun(language)
  local session = sessions.of(language)
  if not session.last then
    vim.notify("Nothing to rerun yet", vim.log.levels.WARN)
  elseif files.save(language.filetypes) then
    sessions.run(session, session.last)
  end
end

return M
