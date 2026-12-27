---Runs a language's commands, one at a time, and reports the result.
---
---Saves the language's files, runs the command in the output split and, if it
---fails, puts the places its output names in the quickfix list.
---
---Each language has a session, which is `idle`, `running` a command, or
---`stopping` it because another one waits to replace it. Every run ends exactly
---once, with one of the results in `user.langs.Result`.

local context = require("langs.engine.context")
local output = require("langs.engine.output")
local quickfix = require("langs.engine.quickfix")

local M = {}

---Output lines to keep for the result. A server can run for days.
local MAX_LINES = 10000

---@type table<string, user.langs.Session>
local sessions = vim.defaulttable(function()
  return { state = "idle" }
end)

---@param language user.langs.Language
---@return user.langs.Session
function M.session_of(language)
  return sessions[language.name]
end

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

---Update the quickfix list, and warn about a failure.
---@param run user.langs.Run one that passed or failed
---@param result user.langs.Result
local function report(run, result)
  local language, title = run.language, title_of(run.command)
  local session = M.session_of(language)
  if result.status == "passed" then
    quickfix.show(session, {}, title)
    return
  end
  -- Without colors and line endings.
  local lines = vim.tbl_map(function(line)
    return (line:gsub("\27%[[%d;]*m", ""):gsub("\r", ""))
  end, result.lines)
  local places = quickfix.find_places(language, lines, run.command.cwd)
  quickfix.show(session, places, title)

  local reason = language.explain and language.explain(lines)
  local hint = reason and (": " .. reason)
    or #places > 0 and (" (%d in quickfix, `]q` for the next)"):format(#places)
    or ""
  vim.notify(title .. " failed" .. hint, vim.log.levels.WARN)
end

---@param run user.langs.Run
---@param result user.langs.Result
local function end_run(run, result)
  if result.status == "not started" then
    vim.notify(result.reason, vim.log.levels.WARN)
  elseif result.status ~= "replaced" then
    report(run, result)
  end
  if run.on_end then
    run.on_end(result)
  end
end

---Reason a command can't start, if any.
---@param command user.langs.Command
---@return string?
local function find_problem(command)
  local program = command.program or command.args[1]
  if vim.fn.executable(program) == 0 then
    return ("Can't find `%s`"):format(program)
  elseif vim.fn.isdirectory(command.cwd) == 0 then
    return ("Can't find the folder `%s`"):format(command.cwd)
  end
end

---@type fun(session: user.langs.Session, run: user.langs.Run)
local start_job

---Called when the program has exited.
---@param session user.langs.Session
---@param code integer
---@param lines string[]
---@param started { sec: integer, nsec: integer }
local function finish_job(session, code, lines, started)
  local run, next_run = session.current, session.next
  session.state, session.job, session.current, session.next = "idle", nil, nil, nil
  if not next_run then
    end_run(run, { status = code == 0 and "passed" or "failed", lines = lines, started = started })
    return
  end
  end_run(run, { status = "replaced" })
  -- May be gone by now: stopping a program can take seconds.
  local problem = find_problem(next_run.command)
  if problem then
    end_run(next_run, { status = "not started", reason = problem })
  else
    start_job(session, next_run)
  end
end

function start_job(session, run)
  if run.on_start then
    run.on_start()
  end
  local command = run.command
  local started = vim.uv.clock_gettime("realtime")
  -- Collected here because the terminal buffer breaks long lines.
  local lines = { "" }
  vim.api.nvim_win_call(output.open_empty(session), function()
    session.job = vim.fn.jobstart(command.args, {
      term = true,
      cwd = command.cwd,
      env = command.env,
      on_stdout = function(_, data)
        -- The first item continues the last line.
        lines[#lines] = lines[#lines] .. data[1]
        vim.list_extend(lines, data, 2)
        if #lines > 2 * MAX_LINES then
          lines = vim.list_slice(lines, #lines - MAX_LINES + 1)
        end
      end,
      on_exit = function(_, code)
        finish_job(session, code, lines, started)
      end,
    })
    session.state, session.current = "running", run
    -- The window follows the output while its cursor is on the last line.
    vim.cmd("normal! G")
  end)
end

---Start a run, after stopping the language's one that is still going. One that
---can't start leaves that one alone.
---@param run user.langs.Run
local function start_run(run)
  local session = M.session_of(run.language)
  local problem = find_problem(run.command)
  if problem then
    end_run(run, { status = "not started", reason = problem })
    return
  end
  session.last = run
  if session.state == "idle" then
    start_job(session, run)
    return
  end
  -- Wait for the exit, because a restarted server needs the old one to release
  -- its port. A program that ignores the signal takes seconds to stop.
  local skipped = session.next
  session.next = run
  if session.state == "running" then
    session.state = "stopping"
    vim.fn.jobstop(session.job)
  end
  if skipped then
    end_run(skipped, { status = "replaced" })
  end
end

---Save, then run a command. Only warns when there is none, it can't start or a
---file can't be saved.
---@param language user.langs.Language
---@param plan fun(): user.langs.Command?, string? called after saving, because it may read the files
---@param hooks? { on_start?: fun(), on_end?: fun(result: user.langs.Result) }
function M.start(language, plan, hooks)
  if not context.save(language) then
    return
  end
  local command, reason = plan()
  if not command then
    vim.notify(reason, vim.log.levels.WARN)
    return
  end
  start_run(vim.tbl_extend("error", { language = language, command = command }, hooks or {}))
end

---Run a language's last command again, where it was started.
---@param language user.langs.Language
function M.rerun(language)
  local last = M.session_of(language).last
  if not last then
    vim.notify("Nothing to rerun yet", vim.log.levels.WARN)
  elseif context.save(language) then
    start_run(last)
  end
end

return M
