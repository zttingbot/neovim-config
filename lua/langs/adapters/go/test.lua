---Go's built-in test framework: the `testing` package, run by `go test`.
---
---Builds the command. `lua/langs/adapters/go/selection.lua` finds the test at
---the cursor, and `lua/langs/adapters/go/coverage.lua` reads the coverage.
---Packages such as testify need nothing else, because `go test` runs their
---tests too.
---@see https://pkg.go.dev/testing

local selection = require("langs.adapters.go.selection")

---@class user.go.Test: user.langs.TestTool
local M = { name = "go test", coverage = require("langs.adapters.go.coverage") }

---The module's folder, or the file's own outside a module, so this fits every
---project.
---@param path string
---@return string
function M.root(path)
  return vim.fs.root(path, "go.mod") or vim.fs.dirname(path)
end

---Every package in the module, as an argument to Go.
M.ALL_PACKAGES = "./..."

---Test a package or module, or only `pkg.test` when it is set.
---@param pkg user.go.Package
---@param extra string[] more flags for `go test`
---@return user.langs.Command
function M.test(pkg, extra)
  -- Failures otherwise name only the file, not its folder.
  local args = { "go", "test", "-fullpath" }
  if pkg.arg ~= M.ALL_PACKAGES then
    -- Run the tests even when Go has a cached result. A whole module can be
    -- slow, so it uses those.
    table.insert(args, "-count=1")
  end
  vim.list_extend(args, extra)
  if pkg.test then
    table.insert(args, "-v")
    vim.list_extend(args, selection.flags(pkg.test, "-"))
  end
  table.insert(args, pkg.arg)
  return { args = args, cwd = pkg.cwd }
end

return M
