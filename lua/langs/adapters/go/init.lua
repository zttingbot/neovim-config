---The parts that `lua/langs/config/go.lua` puts together: what a command
---acts on, how to build and run it, and what to debug.
---
---Commands run from the folder of the nearest `go.mod`, so Go finds the module,
---a `go.work` above it and the right toolchain by itself, whatever Neovim's
---current directory is.
---@see https://pkg.go.dev/cmd/go

local errors = require("langs.adapters.go.errors")
local selection = require("langs.adapters.go.selection")
local test = require("langs.adapters.go.test")

local M = { test = test, parse_line = errors.parse_line }

---@class user.go.Package: user.langs.Target
---@field dir string
---@field arg string the package as an argument to Go
---@field cwd string where to run Go: the module's folder, if there is one
---@field in_module boolean
---@field test? string[] name of the only test to run, then of the subtests in it

---@param path string
---@param root string
---@return user.go.Package
local function package_of(path, root)
  local dir = vim.fs.dirname(path)
  if vim.fn.filereadable(vim.fs.joinpath(root, "go.mod")) == 0 then
    -- Outside a module, Go only accepts files.
    return { path = path, dir = dir, arg = vim.fs.basename(path), cwd = dir, in_module = false }
  end
  local relative = vim.fs.relpath(root, dir)
  -- Without `./`, Go would look for a standard library package.
  local arg = relative == "." and "." or "./" .. relative
  return { path = path, dir = dir, arg = arg, cwd = root, in_module = true }
end

---Find what a command acts on: the package, module or test at the cursor.
---@param context user.langs.Context
---@return user.go.Package?
---@return string? reason there is none
function M.target(context)
  local pkg = package_of(context.path, context.root)
  if context.scope == "cursor" then
    pkg.test = selection.names_around(context.node, context.buf)
    if not pkg.test then
      return nil, "The cursor isn't in a test function"
    end
  elseif context.scope == "project" then
    if not pkg.in_module then
      return nil, "No `go.mod` in this folder or above it"
    end
    pkg.arg = test.ALL_PACKAGES
  end
  return pkg
end

---Only checks that the code compiles: Go would otherwise leave the binary in
---the project.
---@param pkg user.go.Package
---@return user.langs.Command
function M.build(pkg)
  return { args = { "go", "build", "-o", "/dev/null", pkg.arg }, cwd = pkg.cwd }
end

---@param pkg user.go.Package
---@return user.langs.Command
function M.run(pkg)
  return { args = { "go", "run", pkg.arg }, cwd = pkg.cwd }
end

---@param pkg user.go.Package
---@return user.langs.Command
function M.test_for_races(pkg)
  return test.test(pkg, { "-race" })
end

---@param pkg user.go.Package
---@param mode "debug"|"test"
---@param args? string[] arguments to the program or test binary
---@return table
local function debug_settings(pkg, mode, args)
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

---`lua/plugins/debug/delve.lua` starts Delve for these.
---@type user.langs.Debug
M.debug = {
  type = "go",

  ---The current package, or its tests from a test file.
  ---@param pkg user.go.Package
  unit = function(pkg)
    return debug_settings(pkg, vim.endswith(pkg.path, "_test.go") and "test" or "debug")
  end,

  ---Only one test, benchmark, fuzz test or example.
  ---@param pkg user.go.Package
  test = function(pkg)
    local args = selection.flags(pkg.test, "-test.")
    table.insert(args, "-test.v")
    return debug_settings(pkg, "test", args)
  end,
}

return M
