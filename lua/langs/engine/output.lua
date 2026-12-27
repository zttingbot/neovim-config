---Terminal split that shows the output of a language's last command.
---
---Each language has its own, and the next command takes over its window.
---`lua/langs/engine/runner.lua` runs the commands in it.

local M = {}

---@param buf integer
---@return integer window
local function open_split(buf)
  return vim.api.nvim_open_win(buf, false, { split = "below", win = -1, height = 15 })
end

---Replace the last output with an empty buffer, in the same window if it is
---still open.
---@param session user.langs.Session
---@return integer window
function M.open_empty(session)
  local old_buf = session.buf
  session.buf = vim.api.nvim_create_buf(false, true)
  local win = old_buf and vim.fn.bufwinid(old_buf) or -1
  if win == -1 then
    win = open_split(session.buf)
  else
    vim.api.nvim_win_set_buf(win, session.buf)
  end
  if old_buf and vim.api.nvim_buf_is_valid(old_buf) then
    vim.api.nvim_buf_delete(old_buf, { force = true })
  end
  return win
end

---Show or hide the output. Hiding it doesn't stop the program.
---@param session user.langs.Session
function M.toggle(session)
  local buf = session.buf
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
