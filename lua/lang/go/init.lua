---Go commands: build, run, test and coverage, no plugin dependencies.
---
---`after/ftplugin/go.lua` maps them to keys; the config's `init.lua` doesn't
---load this module. Each other file in this folder does one part of the work.
---
---Commands run from the folder of the nearest `go.mod`, so Go finds the module,
---a `go.work` above it and the right toolchain by itself, whatever Neovim's
---current directory is.
---@see https://pkg.go.dev/cmd/go

local coverage = require("lang.go.coverage")
local output = require("lang.go.output")
local quickfix = require("lang.go.quickfix")
local target = require("lang.go.target")

local M = {}

---@class user.go.Command
---@field args string[]
---@field cwd string
---@field title string
---@field coverage_dir? string package folder to mark uncovered lines in

---@type user.go.Command?
local last_command

-- Offer the last arguments again at the prompt.
local last_run_args = ""

---Save modified Go files, because Go reads them from disk.
---@return boolean saved
local function save_go_files()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local is_go = vim.list_contains({ "go", "gomod", "gowork" }, vim.bo[buf].filetype)
    if is_go and vim.bo[buf].modified and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
      local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
        vim.cmd("silent update")
      end)
      if not ok then
        vim.notify("Couldn't save, so nothing ran: " .. err, vim.log.levels.WARN)
        return false
      end
    end
  end
  return true
end

---@param command user.go.Command
local function start(command)
  if vim.fn.executable("go") == 0 then
    vim.notify("`go` isn't on `$PATH`", vim.log.levels.WARN)
    return
  end
  if not save_go_files() then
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
    if command.coverage_dir then
      coverage.load(command.coverage_dir, started)
    end
  end)
end

---@param args string[] arguments to Go
---@param cwd string
---@param coverage_dir? string
local function start_go(args, cwd, coverage_dir)
  start({
    args = vim.list_extend({ "go" }, args),
    cwd = cwd,
    title = "go " .. table.concat(args, " "),
    coverage_dir = coverage_dir,
  })
end

---Run Go on the current package.
---@param args string[] arguments to Go, without the package
---@param covers? boolean whether the command measures coverage
local function on_package(args, covers)
  local pkg = target.current_package()
  if pkg then
    start_go(vim.list_extend(args, { pkg.arg }), pkg.cwd, covers and pkg.dir or nil)
  end
end

---Run Go on every package in the current module.
---@param args string[] arguments to Go, without the packages
local function on_module(args)
  local pkg = target.current_package()
  if pkg and pkg.in_module then
    start_go(vim.list_extend(args, { "./..." }), pkg.cwd)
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

---Pattern for `-run` and `-bench` that matches only this test.
---@param names string[] the test and the subtests in it
---@return string
local function test_pattern(names)
  -- Go matches each part between slashes on its own, also when the slash is in
  -- a subtest's name.
  local parts = vim.split(table.concat(names, "/"), "/")
  return table.concat(
    vim.tbl_map(function(part)
      local pattern = part
        :gsub("[%^%$%.%[%]|()*+?{}\\]", "\\%0")
        -- Go puts control characters in the name as escapes. It turns the ones
        -- left out here, which are spaces, into `_` in the pattern too.
        :gsub(
          "[%z\1-\8\14-\31\127]",
          function(char)
            return "\\\\" .. (({ ["\a"] = "a", ["\b"] = "b" })[char] or ("x%02x"):format(char:byte()))
          end
        )
      return "^" .. pattern .. "$"
    end, parts),
    "/"
  )
end

-- `-fullpath` because failures otherwise name only the file, not its folder.
-- `-count=1` runs the tests even when Go has a cached result.

function M.test_at_cursor()
  local names = target.current_test()
  if not names then
    return
  end
  local args = { "test", "-fullpath", "-count=1", "-v" }
  if vim.startswith(names[1], "Benchmark") then
    -- `-bench` alone would run the package's tests too.
    vim.list_extend(args, { "-run=^$", "-bench=" .. test_pattern(names) })
  else
    table.insert(args, "-run=" .. test_pattern(names))
  end
  on_package(args)
end

function M.test_package()
  on_package({ "test", "-fullpath", "-count=1" })
end

---Test every package in the module. Uses cached results, since a whole module
---can be slow.
function M.test_module()
  on_module({ "test", "-fullpath" })
end

---Test the current package and mark the lines no test ran.
function M.cover_package()
  on_package({ "test", "-fullpath", "-count=1", "-coverprofile=" .. coverage.profile }, true)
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

return M
