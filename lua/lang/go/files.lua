---Saving Go files before Go or Delve reads them from disk.

local M = {}

---Save every modified Go file. Warns when one can't be saved.
---@return boolean saved
function M.save()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local is_go = vim.list_contains({ "go", "gomod", "gowork" }, vim.bo[buf].filetype)
    if is_go and vim.bo[buf].modified and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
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
