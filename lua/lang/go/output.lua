---Terminal split that runs a Go command and shows its output.
---
---It runs one command at a time: starting another stops the previous one and
---takes over its window.

local M = {}

---Output lines to keep for `on_exit`. A server can run for days.
local max_lines = 10000

---@type integer?
local output_buf
---@type integer?
local running_job
---Starts the command that replaces the running one.
---@type fun()?
local start_next

---@param buf integer
---@return integer window
local function open_split(buf)
  return vim.api.nvim_open_win(buf, false, { split = "below", win = -1, height = 15 })
end

---Replace the last output with an empty buffer, in the same window if it is
---still open.
---@return integer window
local function open_empty()
  local old_buf = output_buf
  output_buf = vim.api.nvim_create_buf(false, true)
  local win = old_buf and vim.fn.bufwinid(old_buf) or -1
  if win == -1 then
    win = open_split(output_buf)
  else
    vim.api.nvim_win_set_buf(win, output_buf)
  end
  if old_buf and vim.api.nvim_buf_is_valid(old_buf) then
    vim.api.nvim_buf_delete(old_buf, { force = true })
  end
  return win
end

---@param args string[]
---@param cwd string
---@param on_exit fun(code: integer, lines: string[])
local function start(args, cwd, on_exit)
  -- Collected here because the terminal buffer breaks long lines.
  local lines = { "" }
  vim.api.nvim_win_call(open_empty(), function()
    running_job = vim.fn.jobstart(args, {
      term = true,
      cwd = cwd,
      on_stdout = function(_, data)
        -- The first item continues the last line.
        lines[#lines] = lines[#lines] .. data[1]
        vim.list_extend(lines, data, 2)
        if #lines > 2 * max_lines then
          lines = vim.list_slice(lines, #lines - max_lines + 1)
        end
      end,
      on_exit = function(_, code)
        running_job = nil
        local next_command = start_next
        start_next = nil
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

---Run a command, after stopping the one that still runs.
---@param args string[]
---@param cwd string
---@param on_exit fun(code: integer, lines: string[]) not called if another command replaces this one
function M.run(args, cwd, on_exit)
  if not running_job then
    start(args, cwd, on_exit)
    return
  end
  -- Wait for the exit, because a restarted server needs the old one to release
  -- its port. A program that ignores the signal takes seconds to stop.
  start_next = function()
    start(args, cwd, on_exit)
  end
  vim.fn.jobstop(running_job)
end

---Show or hide the output. Hiding it doesn't stop the program.
function M.toggle()
  if not output_buf or not vim.api.nvim_buf_is_valid(output_buf) then
    vim.notify("No output yet", vim.log.levels.WARN)
    return
  end
  local win = vim.fn.bufwinid(output_buf)
  if win == -1 then
    open_split(output_buf)
  else
    vim.api.nvim_win_close(win, false)
  end
end

return M
