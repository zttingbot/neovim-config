---Fills the quickfix list with the places a failed command names.
---
---`lua/langs/adapters/<language>/errors.lua` finds the place in a line of
---output.

local M = {}

---@param language user.langs.Language
---@param lines string[] output, without colors and line endings
---@param cwd string
---@return user.langs.Place[]
function M.find_places(language, lines, cwd)
  local places = {}
  for _, line in ipairs(lines) do
    local place, last = language.parse_line(line, cwd), places[#places]
    -- Lua's tracebacks start with the place of the error, already listed with
    -- its message.
    local is_repeated = place
      and last
      and not place.text
      and place.filename == last.filename
      and place.lnum == last.lnum
    if place and not is_repeated then
      table.insert(places, vim.tbl_extend("keep", place, { text = "called from here" }))
    end
  end
  return places
end

---Show these places instead of those of the language's last command. Other
---lists, such as another language's or grep results, are kept: `:colder`
---returns to them.
---@param session user.langs.Session
---@param places user.langs.Place[] empty to only clear the last command's
---@param title string
function M.show(session, places, title)
  local is_ours = vim.fn.getqflist({ id = 0 }).id == session.list_id
  if #places > 0 or is_ours then
    vim.fn.setqflist({}, is_ours and "r" or " ", { title = title, items = places })
    session.list_id = vim.fn.getqflist({ id = 0 }).id
  end
end

return M
