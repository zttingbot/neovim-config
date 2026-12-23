---Marks in the sign column for the lines no Go test ran.

local M = {}

---File that `go test -coverprofile` writes to.
M.profile = vim.fs.joinpath(vim.fn.stdpath("run"), ("go-cover-%d.out"):format(vim.fn.getpid()))

local namespace = vim.api.nvim_create_namespace("user_go_coverage")

---Uncovered lines of each file, by path.
---@type table<string, integer[]>
local uncovered = {}
---@type { sec: integer, nsec: integer }
local measured_at = { sec = 0, nsec = 0 }

---Buffers whose changes are watched.
---@type table<integer, true>
local watched = {}

---Read the uncovered lines from the profile, whose lines look like
---`example.com/app/user/user.go:12.20,14.3 2 0`: a range, its number of
---statements and how often it ran.
---@param package_dir string
---@return table<string, integer[]>
local function read_profile(package_dir)
  local ran, missed = {}, {}
  for _, line in ipairs(vim.fn.readfile(M.profile)) do
    local file, first, last, last_col, runs = line:match("([^/]+):(%d+)%.%d+,(%d+)%.(%d+) %d+ (%d+)$")
    if file then
      -- A profile names files by import path, but covers only this package.
      local path = vim.fs.joinpath(package_dir, file)
      local lines = tonumber(runs) > 0 and ran or missed
      lines[path] = lines[path] or {}
      -- The end is exclusive, so column 1 leaves that line out.
      for lnum = tonumber(first), tonumber(last) - (last_col == "1" and 1 or 0) do
        lines[path][lnum] = true
      end
    end
  end

  local result = {}
  for path, lines in pairs(missed) do
    -- `if err != nil {` ran even when its body didn't, and is in both ranges.
    result[path] = vim.tbl_filter(function(lnum)
      return not (ran[path] and ran[path][lnum])
    end, vim.tbl_keys(lines))
  end
  return result
end

---Drop a file's coverage at the first change or reload, because the marks may
---end up on other lines.
---@param buf integer
---@param path string
local function drop_on_change(buf, path)
  if watched[buf] then
    return
  end
  local function drop()
    uncovered[path] = nil
    vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  end
  watched[buf] = vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      watched[buf] = nil
      drop()
      return true -- Stop watching.
    end,
    on_reload = drop,
    -- `:edit` detaches instead of reloading, as does closing the file.
    on_detach = function()
      watched[buf] = nil
      uncovered[path] = nil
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

---@param buf integer
local function mark_buffer(buf)
  vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
  local path = vim.fs.normalize(vim.api.nvim_buf_get_name(buf))
  local lines = uncovered[path]
  -- In a file changed since, the line numbers may be wrong.
  if not lines or vim.bo[buf].modified or changed_since_measured(path) then
    return
  end
  drop_on_change(buf, path)
  local count = vim.api.nvim_buf_line_count(buf)
  for _, lnum in ipairs(lines) do
    if lnum <= count then
      vim.api.nvim_buf_set_extmark(buf, namespace, lnum - 1, 0, {
        sign_text = "▌",
        sign_hl_group = "DiagnosticSignWarn",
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

---Mark the uncovered lines in the profile a test run just wrote.
---@param package_dir string the tested package
---@param started { sec: integer, nsec: integer } when the run started
function M.load(package_dir, started)
  -- A run that doesn't compile writes none.
  if vim.fn.filereadable(M.profile) == 0 then
    return
  end
  uncovered, measured_at = read_profile(package_dir), started
  -- So a later run that writes none doesn't show this one again.
  vim.fn.delete(M.profile)
  mark_loaded_buffers()
end

function M.clear()
  uncovered = {}
  mark_loaded_buffers()
end

---Mark files opened after coverage was measured.
vim.api.nvim_create_autocmd("BufReadPost", {
  group = vim.api.nvim_create_augroup("user_go_coverage", { clear = true }),
  desc = "Show Go coverage",
  pattern = "*.go",
  ---@param args vim.api.keyset.create_autocmd.callback_args
  callback = function(args)
    mark_buffer(args.buf)
  end,
})

return M
