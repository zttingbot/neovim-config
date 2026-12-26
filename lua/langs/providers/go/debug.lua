---What to debug in Go: the current package or the test at the cursor.
---
---`lua/plugins/debug/delve.lua` starts Delve for these.

local target = require("langs.providers.go.target")

---@param pkg user.go.Package
---@param mode "debug"|"test"
---@param args? string[] arguments to the program or test binary
---@return table
local function settings(pkg, mode, args)
  return {
    mode = mode,
    program = pkg.arg,
    args = args,
    -- Build from the module, wherever Neovim's current directory is.
    dlvCwd = pkg.cwd,
    -- The same folders as `go run` and `go test`.
    cwd = mode == "test" and pkg.dir or pkg.cwd,
  }
end

---@type user.langs.Debug
return {
  type = "go",

  ---The current package, or its tests from a test file.
  ---@param pkg user.go.Package
  unit = function(pkg)
    return settings(pkg, vim.endswith(pkg.path, "_test.go") and "test" or "debug")
  end,

  ---Only one test, benchmark, fuzz test or example.
  ---@param pkg user.go.Package
  test = function(pkg)
    local args = target.test_flags(pkg.test, "-test.")
    table.insert(args, "-test.v")
    return settings(pkg, "test", args)
  end,
}
