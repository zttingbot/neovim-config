---Helpers for testing the whole config, on top of Neovim's test framework.
---
---The framework starts an empty Neovim. These start one with this config and
---the installed plugins, parsers and tools instead.
---@see https://neovim.io/doc/user/dev_test/#dev-test-plugin

local t = require("test.testutil")
local n = require("test.functional.testnvim")()

local M = {}

---Collects errors from the start, before `init.lua` runs. lazy.nvim reports a
---failing plugin through `vim.notify` too.
local record_errors = "lua _G.reported_errors = {}; local notify = vim.notify; "
  .. "vim.notify = function(msg, level, opts) "
  .. "if level == vim.log.levels.ERROR then table.insert(_G.reported_errors, msg) end "
  .. "return notify(msg, level, opts) end"

---The user's value of an environment variable that is replaced during a test.
---@param name string
---@return string?
local function user_env(name)
  local value = vim.env["USER_" .. name]
  return value ~= "" and value or nil
end

---Start Neovim with this checkout as its config, even when it isn't in
---`~/.config/nvim`. State, such as undo history and sessions, stays in
---`.deps/`.
function M.start()
  local config = vim.env.XDG_CONFIG_HOME
  vim.fn.mkdir(config, "p")
  -- Link it again every time, in case the checkout moved.
  vim.uv.fs_unlink(config .. "/nvim")
  assert(vim.uv.fs_symlink(vim.fn.getcwd(), config .. "/nvim"))
  vim.env.XDG_DATA_HOME = user_env("XDG_DATA_HOME")
  vim.env.XDG_CACHE_HOME = vim.fs.dirname(config) .. "/cache"

  n.clear({ args_rm = { "-u", "--cmd" }, args = { "-n", "--cmd", record_errors } })
  t.retry(nil, 10000, function()
    t.eq(1, n.eval("v:vim_did_enter"))
  end)

  -- Programs Neovim starts, such as a version manager or Go, need the user's
  -- folders. Passed in one table because either may be unset, and separate
  -- arguments can't have gaps.
  n.exec_lua(function(user)
    vim.env.XDG_CONFIG_HOME = user.config
    vim.env.XDG_CACHE_HOME = user.cache
  end, { config = user_env("XDG_CONFIG_HOME"), cache = user_env("XDG_CACHE_HOME") })
end

---Fail if Neovim or a plugin reported an error.
function M.expect_no_errors()
  t.eq({}, n.exec_lua("return _G.reported_errors"))
  t.eq("", n.eval("v:errmsg"))
end

---Skip the test unless every parser is installed.
---@param ... string languages
function M.need_parsers(...)
  for _, lang in ipairs({ ... }) do
    local found = n.exec_lua(function(name)
      return vim.treesitter.language.add(name) == true
    end, lang)
    t.skip(not found, "no treesitter parser for " .. lang)
  end
end

---Skip the test unless the command runs. A version manager's shim exists even
---when it has no version to run, so finding the executable isn't enough.
---@param ... string
function M.need_command(...)
  local cmd = { ... }
  local works = n.exec_lua(function(args)
    return vim.fn.executable(args[1]) == 1 and vim.system(args):wait().code == 0
  end, cmd)
  t.skip(not works, ("`%s` doesn't work here"):format(table.concat(cmd, " ")))
end

---@return string
function M.buffer()
  return table.concat(n.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
end

---Wait until the buffer has this text.
---@param want string
function M.expect_buffer(want)
  t.retry(nil, 15000, function()
    t.eq(want, M.buffer())
  end)
end

---Save, then check that neither the buffer nor the file changed. To cover what
---a server could do on save, wait until it is ready first.
function M.expect_save_changes_nothing()
  local before = M.buffer()
  n.command("silent write")
  vim.uv.sleep(500)
  t.eq(before, M.buffer())
  t.eq(before, table.concat(vim.fn.readfile(n.api.nvim_buf_get_name(0)), "\n"))
end

---Open an empty buffer and type into it, without the completion menu.
---@param filetype string
---@param keys string in `<CR>` notation
function M.type(filetype, keys)
  n.command("enew! | setfiletype " .. filetype)
  n.command("let b:completion = v:false")
  n.feed("i" .. keys .. "<Esc>")
end

---Create a project in a temporary folder and open its first file.
---@param files { [1]: string, [2]: string }[] path and content
---@return string dir
function M.open_project(files)
  local dir = vim.fn.tempname()
  for _, file in ipairs(files) do
    local path = vim.fs.joinpath(dir, file[1])
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    vim.fn.writefile(vim.split(file[2], "\n"), path)
  end
  n.command("edit " .. vim.fs.joinpath(dir, files[1][1]))
  return dir
end

return M
