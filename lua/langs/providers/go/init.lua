---Go: what to build, run, test and debug. Only debugging needs a plugin.
---
---`lua/langs/init.lua` explains the fields and maps the keys. Each other file
---in this folder does one part of the work.
---
---Commands run from the folder of the nearest `go.mod`, so Go finds the module,
---a `go.work` above it and the right toolchain by itself, whatever Neovim's
---current directory is.
---@see https://pkg.go.dev/cmd/go

local errors = require("langs.providers.go.errors")
local target = require("langs.providers.go.target")

---@param pkg user.go.Package
---@param extra string[]
---@return user.langs.Command
local function test(pkg, extra)
  -- Failures otherwise name only the file, not its folder.
  local args = { "go", "test", "-fullpath" }
  if pkg.arg ~= target.ALL_PACKAGES then
    -- Run the tests even when Go has a cached result. A whole module can be
    -- slow, so it uses those.
    table.insert(args, "-count=1")
  end
  vim.list_extend(args, extra)
  if pkg.test then
    table.insert(args, "-v")
    vim.list_extend(args, target.test_flags(pkg.test, "-"))
  end
  table.insert(args, pkg.arg)
  return { args = args, cwd = pkg.cwd }
end

---@param pkg user.go.Package
---@return user.langs.Command
local function test_for_races(pkg)
  return test(pkg, { "-race" })
end

---@type user.langs.OwnKey[]
local KEYS = {
  -- Needs a C compiler.
  { "<localleader>P", test_for_races, scope = "unit", desc = "Test %s %s for data races" },
}

---@type user.langs.Language
return {
  name = "Go",
  filetypes = { "go", "gomod", "gowork" },
  parser = "go",
  scopes = { cursor = "function under cursor", unit = "package", project = "module" },
  target = target.find,
  parse_line = errors.parse_line,
  test = test,
  coverage = require("langs.providers.go.coverage"),
  debug = require("langs.providers.go.debug"),
  keys = KEYS,

  ---Only checks that the code compiles: Go would otherwise leave the binary in
  ---the project.
  ---@param pkg user.go.Package
  build = function(pkg)
    return { args = { "go", "build", "-o", "/dev/null", pkg.arg }, cwd = pkg.cwd }
  end,

  ---@param pkg user.go.Package
  run = function(pkg)
    return { args = { "go", "run", pkg.arg }, cwd = pkg.cwd }
  end,
}
