---Terminal split that runs a command and shows its output.
---
---Each language has its own split and runs one command at a time: starting
---another stops the previous one and takes over its window.

local M = {}

---Output lines to keep for `on_exit`. A server can run for days.
local MAX_LINES = 10000

---@class user.langs.RunOpts
---@field cwd string
---@field env? table<string, string> added to Neovim's environment
---@field on_start? fun() called when the previous command has stopped

---Output of each language, by name. `start_next` starts the command that
---replaces the running one.
---@type table<string, { buf?: integer, job?: integer, start_next?: fun() }>
local outputs = vim.defaulttable(function()
  return {}
end)

---@param buf integer
---@return integer window
local function open_split(buf)
  return vim.api.nvim_open_win(buf, false, { split = "below", win = -1, height = 15 })
end

---Replace the last output with an empty buffer, in the same window if it is
---still open.
---@param output { buf?: integer }
---@return integer window
local function open_empty(output)
  local old_buf = output.buf
  output.buf = vim.api.nvim_create_buf(false, true)
  local win = old_buf and vim.fn.bufwinid(old_buf) or -1
  if win == -1 then
    win = open_split(output.buf)
  else
    vim.api.nvim_win_set_buf(win, output.buf)
  end
  if old_buf and vim.api.nvim_buf_is_valid(old_buf) then
    vim.api.nvim_buf_delete(old_buf, { force = true })
  end
  return win
end

---@param output { job?: integer, start_next?: fun() }
---@param args string[]
---@param opts user.langs.RunOpts
---@param on_exit fun(code: integer, lines: string[])
local function start(output, args, opts, on_exit)
  if opts.on_start then
    opts.on_start()
  end
  -- Collected here because the terminal buffer breaks long lines.
  local lines = { "" }
  vim.api.nvim_win_call(open_empty(output), function()
    output.job = vim.fn.jobstart(args, {
      term = true,
      cwd = opts.cwd,
      env = opts.env,
      on_stdout = function(_, data)
        -- The first item continues the last line.
        lines[#lines] = lines[#lines] .. data[1]
        vim.list_extend(lines, data, 2)
        if #lines > 2 * MAX_LINES then
          lines = vim.list_slice(lines, #lines - MAX_LINES + 1)
        end
      end,
      on_exit = function(_, code)
        output.job = nil
        local next_command = output.start_next
        output.start_next = nil
        if next_command then
          next_command()
        else
          on_exit(code, lines)
        end
      end,
    })
    -- The window follows the output while its cursor is on the last line.
    vim.cmd("normal! G")
  end)
end

---Run a command, after stopping the language's one that still runs.
---@param language user.langs.Language
---@param args string[]
---@param opts user.langs.RunOpts
---@param on_exit fun(code: integer, lines: string[]) not called if another command replaces this one
function M.run(language, args, opts, on_exit)
  local output = outputs[language.name]
  if not output.job then
    start(output, args, opts, on_exit)
    return
  end
  -- Wait for the exit, because a restarted server needs the old one to release
  -- its port. A program that ignores the signal takes seconds to stop.
  output.start_next = function()
    start(output, args, opts, on_exit)
  end
  vim.fn.jobstop(output.job)
end

---Show or hide a language's output. Hiding it doesn't stop the program.
---@param language user.langs.Language
function M.toggle(language)
  local buf = outputs[language.name].buf
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    vim.notify("No output yet", vim.log.levels.WARN)
    return
  end
  local win = vim.fn.bufwinid(buf)
  if win == -1 then
    open_split(buf)
  else
    vim.api.nvim_win_close(win, false)
  end
end

return M
