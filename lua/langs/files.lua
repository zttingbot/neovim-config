---Saves a language's files before a command or debugger reads them from disk.

local M = {}

---Save every modified file of these filetypes. Warns when one can't be saved.
---@param filetypes string[]
---@return boolean saved
function M.save(filetypes)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local matches = vim.list_contains(filetypes, vim.bo[buf].filetype)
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
