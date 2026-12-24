---Helpers for testing Lua projects.

local t = require("test.testutil")

local M = {}

---Packages the Lua specs need. Delete `.deps/lua` after changing them.
local PACKAGES = { { "busted", "2.3.0" }, { "luacov", "0.17.0" } }

---Give a project its own `lua` with busted and LuaCov, like the one
---`luarocks init` creates. All projects share the packages in `.deps/`, which
---the first test installs. Skip the test if that fails, such as without a
---network.
---@param dir string
function M.add_lua(dir)
  t.skip(vim.fn.executable("luarocks") == 0, "no luarocks")
  local tree = vim.fs.joinpath(vim.fn.getcwd(), ".deps", "lua")
  if not vim.uv.fs_stat(tree) then
    -- Renamed when complete, so a failed install isn't used later.
    local partial = ("%s.%d.tmp"):format(tree, vim.fn.getpid())
    local works = vim.iter(PACKAGES):all(function(package)
      local install = vim.list_extend({ "luarocks", "--tree", partial, "install" }, package)
      return vim.system(install):wait().code == 0
    end) and vim.uv.fs_rename(partial, tree)
    if not works then
      vim.fn.delete(partial, "rf")
    end
    t.skip(not works, "can't install busted and LuaCov")
  end
  local lua = vim.fs.joinpath(dir, "lua")
  vim.fn.writefile({
    "#!/bin/sh",
    ("eval \"$(luarocks --tree '%s' path)\""):format(tree),
    'exec "$(luarocks config variables.LUA)" "$@"',
  }, lua)
  assert(vim.fn.setfperm(lua, "rwxr-xr-x") == 1)
end

return M
