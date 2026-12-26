---Runs the commands of each language, one at a time, and keeps what the next
---key needs to know about them.
---
---A session is `idle`, `running` a command, or `stopping` it because another one
---waits to replace it. Every run ends exactly once, with one of the results
---below.

local output = require("langs.output")

local M = {}

---Output lines to keep for the result. A server can run for days.
local MAX_LINES = 10000

---@class user.langs.Result
---@field status "passed"|"failed"|"replaced"|"not started"
---@field reason? string why it didn't start
---@field lines? string[] output of a command that passed or failed
---@field started? { sec: integer, nsec: integer } when that command started

---@class user.langs.Run
---@field command user.langs.Command
---@field on_start? fun() called right before it starts, when the previous command has stopped
---@field on_end fun(result: user.langs.Result)

---@class user.langs.Session
---@field state "idle"|"running"|"stopping"
---@field job? integer
---@field buf? integer output of the last command
---@field current? user.langs.Run
---@field next? user.langs.Run starts when the current one has stopped
---@field last? user.langs.Run what to rerun
---@field list_id? integer quickfix list with the last failures
---@field arguments? string last given to a program, to offer again at the prompt

---@type table<string, user.langs.Session>
local sessions = vim.defaulttable(function()
  return { state = "idle" }
end)

---@param language user.langs.Language
---@return user.langs.Session
function M.of(language)
  return sessions[language.name]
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
local start

---@param session user.langs.Session
---@param code integer
---@param lines string[]
---@param started { sec: integer, nsec: integer }
local function finish(session, code, lines, started)
  local run, next_run = session.current, session.next
  session.state, session.job, session.current, session.next = "idle", nil, nil, nil
  if not next_run then
    run.on_end({ status = code == 0 and "passed" or "failed", lines = lines, started = started })
    return
  end
  run.on_end({ status = "replaced" })
  -- May be gone by now: stopping a program can take seconds.
  local problem = find_problem(next_run.command)
  if problem then
    next_run.on_end({ status = "not started", reason = problem })
  else
    start(session, next_run)
  end
end

function start(session, run)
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
        finish(session, code, lines, started)
      end,
    })
    session.state, session.current = "running", run
    -- The window follows the output while its cursor is on the last line.
    vim.cmd("normal! G")
  end)
end

---Run a command, after stopping the session's one that still runs. One that
---can't start leaves that one alone.
---@param session user.langs.Session
---@param run user.langs.Run
function M.run(session, run)
  local problem = find_problem(run.command)
  if problem then
    run.on_end({ status = "not started", reason = problem })
    return
  end
  session.last = run
  if session.state == "idle" then
    start(session, run)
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
    skipped.on_end({ status = "replaced" })
  end
end

return M
