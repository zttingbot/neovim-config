---Finds what a key acts on: reads the current buffer and cursor once, and lets
---the language choose the target from that.

local M = {}

---Smallest syntax node at the cursor.
---@param language user.langs.Language
---@param buf integer
---@return TSNode?
---@return string? reason there is none
local function node_at_cursor(language, buf)
  local parser = vim.treesitter.get_parser(buf, language.parser, { error = false })
  if not parser then
    return nil,
      ("Finding the test needs the %s treesitter parser: `:TSInstall %s`"):format(language.name, language.parser)
  end
  parser:parse()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  -- The indent before a test is outside it.
  local indent = #vim.api.nvim_get_current_line():match("^%s*")
  return vim.treesitter.get_node({ bufnr = buf, pos = { row - 1, math.max(col, indent) } })
end

---@param language user.langs.Language
---@param scope user.langs.Scope
---@return user.langs.Context?
---@return string? reason there is none
local function current(language, scope)
  local buf = vim.api.nvim_get_current_buf()
  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" or vim.bo[buf].buftype ~= "" then
    return nil, "This buffer isn't a file on disk"
  end
  local node, reason
  if scope == "cursor" and language.parser then
    node, reason = node_at_cursor(language, buf)
    if reason then
      return nil, reason
    end
  end
  return { scope = scope, buf = buf, path = vim.fs.normalize(vim.fs.abspath(path)), node = node }
end

---Find what a command acts on. Warns when there is nothing.
---@param language user.langs.Language
---@param scope user.langs.Scope
---@return user.langs.Target?
function M.find_target(language, scope)
  local context, reason = current(language, scope)
  local target
  if context then
    target, reason = language.target(context)
  end
  if not target and reason then
    vim.notify(reason, vim.log.levels.WARN)
  end
  return target
end

return M
