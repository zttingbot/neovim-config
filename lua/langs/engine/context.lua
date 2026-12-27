---The buffers open in Neovim: where a key was pressed, and which files to save
---before a command or debugger reads them from disk.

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

---Read the current buffer and cursor.
---@param language user.langs.Language
---@param scope user.langs.Scope
---@return user.langs.Context?
---@return string? reason there is none
function M.read(language, scope)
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

---Save every modified file of a language. Warns when one can't be saved.
---@param language user.langs.Language
---@return boolean saved
function M.save(language)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local matches = vim.list_contains(language.filetypes, vim.bo[buf].filetype)
    if matches and vim.bo[buf].modified and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
      local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
        vim.cmd("silent update")
      end)
      if not ok then
        vim.notify("Couldn't save, so nothing ran: " .. err, vim.log.levels.WARN)
        return false
      end
    end
  end
  return true
end

return M
