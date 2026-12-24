---Fills the quickfix list with the places a failed command names.
---
---`lua/lang/<language>/errors.lua` finds the place in a line of output.

local M = {}

---Last list of each language, by name.
---@type table<string, integer>
local list_ids = {}

---Show the places these lines name, replacing those of the language's last
---command. Other lists, such as another language's or grep results, are kept:
---`:colder` returns to them.
---@param language user.lang.Language
---@param lines string[] empty to only clear the last command's places
---@param cwd string
---@param title string
---@return integer count
function M.update(language, lines, cwd, title)
  local items = {}
  for _, line in ipairs(lines) do
    line = line:gsub("\27%[[%d;]*m", ""):gsub("\r", "")
    -- Appends nothing when the line names no place.
    items[#items + 1] = language.parse_line(line, cwd)
  end
  local is_ours = vim.fn.getqflist({ id = 0 }).id == list_ids[language.name]
  if #items > 0 or is_ours then
    vim.fn.setqflist({}, is_ours and "r" or " ", { title = title, items = items })
    list_ids[language.name] = vim.fn.getqflist({ id = 0 }).id
  end
  return #items
end

return M
