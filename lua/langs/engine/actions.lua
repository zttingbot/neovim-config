---What each key in `lua/langs/keymaps.lua` does with a language and its target.
---
---`lua/langs/init.lua` only maps the keys that the language can do.

local coverage = require("langs.engine.coverage")
local debugger = require("langs.engine.debug")
local output = require("langs.engine.output")
local resolver = require("langs.engine.resolver")
local runner = require("langs.engine.runner")

local M = {}

---Run what a function of the language returns for the target.
---@param language user.langs.Language
---@param target user.langs.Target
---@param plan fun(target: user.langs.Target): user.langs.Command?, string?
function M.start(language, target, plan)
  runner.start(language, function()
    return plan(target)
  end)
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.build(language, target)
  M.start(language, target, language.build)
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.run(language, target)
  M.start(language, target, language.run)
end

---Asks for arguments, written as in a shell.
---@param language user.langs.Language
---@param target user.langs.Target
function M.run_with_arguments(language, target)
  local session = runner.session_of(language)
  vim.ui.input({ prompt = "Arguments: ", default = session.arguments }, function(input)
    if not input then
      return
    end
    session.arguments = input
    M.start(language, target, function()
      return runner.with_arguments(language.run(target), input)
    end)
  end)
end

---Start the project's development server.
---@param language user.langs.Language
---@param target user.langs.Target
function M.serve(language, target)
  local server, root = resolver.find_server(language, target.path)
  if not server then
    local names = vim.tbl_map(function(known)
      return known.name
    end, language.servers)
    vim.notify("No server found for this project. Looked for " .. table.concat(names, ", "), vim.log.levels.WARN)
    return
  end
  M.start(language, target, function()
    local args = vim.list_slice(server.command)
    if language.find_program then
      args[1] = language.find_program(args[1], target.path)
    end
    return { args = args, cwd = root, title = table.concat(server.command, " ") }
  end)
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.test(language, target)
  M.start(language, target, function()
    return target.test_tool.test(target, {})
  end)
end

---Runs the same tests as `test`, then marks the lines they ran and missed.
---@param language user.langs.Language
---@param target user.langs.Target
function M.cover(language, target)
  local tool = target.test_tool
  local measure = tool.coverage
  if not measure then
    vim.notify(("Coverage doesn't work with `%s`"):format(tool.name), vim.log.levels.WARN)
    return
  end
  -- Only this run writes here, so it can't read the report of another.
  local folder = vim.fn.tempname()
  runner.start(language, function()
    local test = tool.test(target, measure.args(folder))
    if not measure.env then
      return test
    end
    local env = vim.tbl_extend("force", test.env or {}, measure.env(folder))
    return vim.tbl_extend("force", test, { env = env })
  end, {
    on_start = function()
      vim.fn.mkdir(folder, "p")
    end,
    on_end = function(result)
      -- Failing tests still measure coverage.
      local finished = result.status == "passed" or result.status == "failed"
      local lines = finished and measure.read(target, folder)
      vim.fn.delete(folder, "rf")
      if lines then
        coverage.show(lines, result.started)
      end
    end,
  })
end

M.debug = debugger.test
M.clear_coverage = coverage.clear
M.rerun = runner.rerun

---@param language user.langs.Language
function M.toggle_output(language)
  output.toggle(runner.session_of(language))
end

return M
