---Helpers for testing Lua projects.

local t = require("test.testutil")

local M = {}

---Package the Lua specs need. Delete `.deps/lua` after changing it.
local BUSTED = { "busted", "2.3.0" }

---Give a project its own `lua` with busted, like the one `luarocks init`
---creates. All projects share the packages in `.deps/`, which the first test
---installs. Skip the test if that fails, such as without a network.
---@param dir string
function M.add_lua(dir)
  t.skip(vim.fn.executable("luarocks") == 0, "no luarocks")
  local tree = vim.fs.joinpath(vim.fn.getcwd(), ".deps", "lua")
  if not vim.uv.fs_stat(tree) then
    -- Renamed when complete, so a failed install isn't used later.
    local partial = ("%s.%d.tmp"):format(tree, vim.fn.getpid())
    local install = vim.list_extend({ "luarocks", "--tree", partial, "install" }, BUSTED)
    local works = vim.system(install):wait().code == 0 and vim.uv.fs_rename(partial, tree)
    if not works then
      vim.fn.delete(partial, "rf")
    end
    t.skip(not works, "can't install busted")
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
