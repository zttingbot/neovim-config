---Go commands: build, run, test, coverage and debug. Only debug needs a plugin.
---
---`after/ftplugin/go.lua` maps them to keys; the config's `init.lua` doesn't
---load this module. Each other file in this folder does one part of the work.
---
---Commands run from the folder of the nearest `go.mod`, so Go finds the module,
---a `go.work` above it and the right toolchain by itself, whatever Neovim's
---current directory is.
---@see https://pkg.go.dev/cmd/go

local coverage = require("lang.go.coverage")
local debug_session = require("lang.go.debug")
local files = require("lang.go.files")
local output = require("lang.go.output")
local quickfix = require("lang.go.quickfix")
local target = require("lang.go.target")

local M = {}

local COVER_FLAG = "-coverprofile=" .. coverage.profile

---@class user.go.Command
---@field args string[]
---@field cwd string
---@field title string
---@field covers? user.go.Package where to mark lines, if the command measures coverage

---@type user.go.Command?
local last_command

-- Offer the last arguments again at the prompt.
local last_run_args = ""

---@param command user.go.Command
local function start(command)
  if vim.fn.executable("go") == 0 then
    vim.notify("`go` isn't on `$PATH`", vim.log.levels.WARN)
    return
  end
  if not files.save() then
    return
  end
  last_command = command
  local started = vim.uv.clock_gettime("realtime")
  output.run(command.args, command.cwd, function(code, lines)
    local failed = code ~= 0
    local count = quickfix.update(failed and lines or {}, command.cwd, command.title)
    if failed then
      local hint = count > 0 and (" (%d in quickfix, `]q` for the next)"):format(count) or ""
      vim.notify(command.title .. " failed" .. hint, vim.log.levels.WARN)
    end
    -- Failing tests still measure coverage.
    if command.covers then
      coverage.load(command.covers, started)
    end
  end)
end

---@param args string[] arguments to Go
---@param cwd string
---@param covers? user.go.Package
local function start_go(args, cwd, covers)
  start({
    args = vim.list_extend({ "go" }, args),
    cwd = cwd,
    title = "go " .. table.concat(args, " "),
    covers = covers,
  })
end

---Run Go on the current package.
---@param args string[] arguments to Go, without the package
---@param covers? boolean whether the command measures coverage
local function on_package(args, covers)
  local pkg = target.current_package()
  if pkg then
    start_go(vim.list_extend(args, { pkg.arg }), pkg.cwd, covers and pkg or nil)
  end
end

---Run Go on every package in the current module.
---@param args string[] arguments to Go, without the packages
---@param covers? boolean whether the command measures coverage
local function on_module(args, covers)
  local pkg = target.current_package()
  if pkg and pkg.in_module then
    start_go(vim.list_extend(args, { "./..." }), pkg.cwd, covers and pkg or nil)
  elseif pkg then
    vim.notify("No `go.mod` in this folder or above it", vim.log.levels.WARN)
  end
end

-- Building only checks that the code compiles: Go would otherwise leave the
-- binary in the project.

function M.build_package()
  on_package({ "build", "-o", "/dev/null" })
end

function M.build_module()
  on_module({ "build", "-o", "/dev/null" })
end

function M.run()
  on_package({ "run" })
end

---Run the current package with arguments, written as in a shell.
function M.run_with_args()
  local pkg = target.current_package()
  if not pkg then
    return
  end
  vim.ui.input({ prompt = "Arguments: ", default = last_run_args }, function(input)
    if not input then
      return
    end
    last_run_args = input
    start({
      args = { "sh", "-c", 'exec go run "$0" ' .. input, pkg.arg },
      cwd = pkg.cwd,
      title = ("go run %s %s"):format(pkg.arg, input),
    })
  end)
end

-- `-fullpath` because failures otherwise name only the file, not its folder.
-- `-count=1` runs the tests even when Go has a cached result.

function M.test_at_cursor()
  local args = target.current_test_args("-")
  if args then
    on_package(vim.list_extend({ "test", "-fullpath", "-count=1", "-v" }, args))
  end
end

function M.test_package()
  on_package({ "test", "-fullpath", "-count=1" })
end

---Test every package in the module. Uses cached results, since a whole module
---can be slow.
function M.test_module()
  on_module({ "test", "-fullpath" })
end

-- The same tests as above, marking the lines they ran and those they missed.

function M.cover_test_at_cursor()
  local args = target.current_test_args("-")
  if args then
    on_package(vim.list_extend({ "test", "-fullpath", "-count=1", "-v", COVER_FLAG }, args), true)
  end
end

function M.cover_package()
  on_package({ "test", "-fullpath", "-count=1", COVER_FLAG }, true)
end

function M.cover_module()
  on_module({ "test", "-fullpath", COVER_FLAG }, true)
end

M.clear_coverage = coverage.clear

---Run the last command again, for the package it was started in.
function M.rerun()
  if last_command then
    start(last_command)
  else
    vim.notify("Nothing to rerun yet", vim.log.levels.WARN)
  end
end

M.toggle_output = output.toggle

M.debug_test_at_cursor = debug_session.test_at_cursor

return M
