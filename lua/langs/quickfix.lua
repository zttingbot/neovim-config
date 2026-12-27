---Fills the quickfix list with the places a failed command names.
---
---`lua/langs/providers/<language>/errors.lua` finds the place in a line of
---output.

local sessions = require("langs.session")

local M = {}

---Show the places these lines name, replacing those of the language's last
---command. Other lists, such as another language's or grep results, are kept:
---`:colder` returns to them.
---@param language user.langs.Language
---@param lines string[] empty to only clear the last command's places
---@param cwd string
---@param title string
---@return integer count
function M.update(language, lines, cwd, title)
  local items = {}
  for _, line in ipairs(lines) do
    local place, last = language.parse_line(line, cwd), items[#items]
    -- Lua's tracebacks start with the place of the error, already listed with
    -- its message.
    local is_repeated = place
      and last
      and not place.text
      and place.filename == last.filename
      and place.lnum == last.lnum
    if place and not is_repeated then
      table.insert(items, vim.tbl_extend("keep", place, { text = "called from here" }))
    end
  end
  local session = sessions.of(language)
  local is_ours = vim.fn.getqflist({ id = 0 }).id == session.list_id
  if #items > 0 or is_ours then
    vim.fn.setqflist({}, is_ours and "r" or " ", { title = title, items = items })
    session.list_id = vim.fn.getqflist({ id = 0 }).id
  end
  return #items
end

return M
