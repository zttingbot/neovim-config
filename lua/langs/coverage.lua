---Marks in the sign column for the lines tests ran and those they missed.
---
---Each language reads its own coverage report and passes the lines here. The
---marks show the last measurement only, whatever its language, and a file loses
---them when it changes.

local M = {}

local namespace = vim.api.nvim_create_namespace("user_coverage")

---Whether each measured line ran, by path and line number.
---@alias user.langs.CoveredLines table<string, table<integer, boolean>>

---@type user.langs.CoveredLines
local measured = {}
---@type { sec: integer, nsec: integer }
local measured_at = { sec = 0, nsec = 0 }

---Buffers whose changes are watched.
---@type table<integer, true>
local watched = {}

---Drop a file's coverage at the first change or reload, because the marks may
---end up on other lines.
---@param buf integer
---@param path string
local function drop_on_change(buf, path)
  if watched[buf] then
    return
  end
  local function drop()
    measured[path] = nil
    vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  end
  watched[buf] = vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      watched[buf] = nil
      drop()
      -- Stops watching.
      return true
    end,
    on_reload = drop,
    -- `:edit` detaches instead of reloading, as does closing the file.
    on_detach = function()
      watched[buf] = nil
      measured[path] = nil
    end,
  }) or nil
end

---@param path string
---@return boolean
local function changed_since_measured(path)
  local stat = vim.uv.fs_stat(path)
  if not stat then
    return true
  end
  local mtime = stat.mtime
  return mtime.sec > measured_at.sec or (mtime.sec == measured_at.sec and mtime.nsec > measured_at.nsec)
end

---Replace a buffer's marks with those of the last measurement, if it has any.
---@param buf integer
local function mark_buffer(buf)
  vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  local path = vim.fs.normalize(vim.api.nvim_buf_get_name(buf))
  local lines = measured[path]
  -- In a file changed since, the line numbers may be wrong.
  if not lines or vim.bo[buf].modified or changed_since_measured(path) then
    return
  end
  drop_on_change(buf, path)
  for lnum = 1, vim.api.nvim_buf_line_count(buf) do
    if lines[lnum] ~= nil then
      vim.api.nvim_buf_set_extmark(buf, namespace, lnum - 1, 0, {
        sign_text = "▌",
        sign_hl_group = lines[lnum] and "DiagnosticSignOk" or "DiagnosticSignWarn",
        -- Above git changes and diagnostics; the column fits one sign.
        priority = 20,
      })
    end
  end
end

local function mark_loaded_buffers()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      mark_buffer(buf)
    end
  end
end

---Mark the lines a test run just measured, replacing those of the last one.
---@param lines user.langs.CoveredLines
---@param started { sec: integer, nsec: integer } when the run started
function M.show(lines, started)
  measured, measured_at = lines, started
  mark_loaded_buffers()
end

---Remove the marks from every file and forget the measurement.
function M.clear()
  measured = {}
  mark_loaded_buffers()
end

---Mark files opened after coverage was measured.
vim.api.nvim_create_autocmd("BufReadPost", {
  group = vim.api.nvim_create_augroup("user_coverage", { clear = true }),
  desc = "Show test coverage",
  ---@param args vim.api.keyset.create_autocmd.callback_args
  callback = function(args)
    mark_buffer(args.buf)
  end,
})

return M
