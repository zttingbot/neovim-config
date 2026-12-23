---Marks in the sign column for the lines Go tests ran and those they missed.

local M = {}

---File that `go test -coverprofile` writes to.
M.profile = vim.fs.joinpath(vim.fn.stdpath("run"), ("go-cover-%d.out"):format(vim.fn.getpid()))

local namespace = vim.api.nvim_create_namespace("user_go_coverage")

---Whether each measured line ran, by path and line number.
---@type table<string, table<integer, boolean>>
local measured = {}
---@type { sec: integer, nsec: integer }
local measured_at = { sec = 0, nsec = 0 }

---Buffers whose changes are watched.
---@type table<integer, true>
local watched = {}

---Name of the module in a folder, which starts its packages' import paths.
---@param root string
---@return string?
local function module_name(root)
  for line in io.lines(vim.fs.joinpath(root, "go.mod")) do
    local name = line:match('^module%s+"?([^%s"]+)')
    if name then
      return name
    end
  end
end

---Read which lines ran from the profile, whose lines look like
---`example.com/app/user/user.go:12.20,14.3 2 0`: a range, its number of
---statements and how often it ran.
---@param pkg user.go.Package
---@return table<string, table<integer, boolean>>
local function read_profile(pkg)
  local prefix = pkg.in_module and (module_name(pkg.cwd) or "") .. "/"
  local result = {}
  for _, line in ipairs(vim.fn.readfile(M.profile)) do
    local file, first, last, last_col, runs = line:match("^(.+):(%d+)%.%d+,(%d+)%.(%d+) %d+ (%d+)$")
    if file then
      local path
      if prefix and vim.startswith(file, prefix) then
        path = vim.fs.joinpath(pkg.cwd, file:sub(#prefix + 1))
      else
        -- Outside a module there is no import path, only one folder.
        path = vim.fs.joinpath(pkg.dir, vim.fs.basename(file))
      end
      result[path] = result[path] or {}
      -- The end is exclusive, so column 1 leaves that line out.
      for lnum = tonumber(first), tonumber(last) - (last_col == "1" and 1 or 0) do
        -- `if err != nil {` ran even when its body didn't, and is in both
        -- ranges.
        result[path][lnum] = result[path][lnum] or tonumber(runs) > 0
      end
    end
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
    measured[path] = nil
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
  for lnum, text in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    -- A range also holds the blank lines and comments between its statements.
    if lines[lnum] ~= nil and text:find("%S") and not text:find("^%s*//") then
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

---Mark the lines in the profile a test run just wrote.
---@param pkg user.go.Package the tested package, or one in the tested module
---@param started { sec: integer, nsec: integer } when the run started
function M.load(pkg, started)
  -- A run that doesn't compile writes none.
  if vim.fn.filereadable(M.profile) == 0 then
    return
  end
  measured, measured_at = read_profile(pkg), started
  -- So a later run that writes none doesn't show this one again.
  vim.fn.delete(M.profile)
  mark_loaded_buffers()
end

function M.clear()
  measured = {}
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
