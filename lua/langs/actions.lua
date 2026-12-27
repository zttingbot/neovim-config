---What the keys in `lua/langs/keymaps.lua` do with a language and its target.
---
---`lua/langs/init.lua` explains the fields of a language, finds the target and
---only maps the keys whose fields the language has.

local command = require("langs.command")
local coverage = require("langs.coverage")
local debugger = require("langs.debug")
local output = require("langs.output")
local sessions = require("langs.session")

local M = {}

---Run what a function of the language returns for the target.
---@param language user.langs.Language
---@param target user.langs.Target
---@param plan fun(target: user.langs.Target): user.langs.Command
function M.start(language, target, plan)
  command.start(language, function()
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
  local session = sessions.of(language)
  vim.ui.input({ prompt = "Arguments: ", default = session.arguments }, function(input)
    if not input then
      return
    end
    session.arguments = input
    command.start(language, function()
      return command.with_arguments(language.run(target), input)
    end)
  end)
end

---@param language user.langs.Language
---@param target user.langs.Target
function M.test(language, target)
  command.start(language, function()
    return language.test(target, {})
  end)
end

---Runs the same tests as `test`, then marks the lines they ran and missed.
---@param language user.langs.Language
---@param target user.langs.Target
function M.cover(language, target)
  local measure = language.coverage
  -- Only this run writes here, so it can't read the report of another.
  local folder = vim.fn.tempname()
  command.start(language, function()
    local test = language.test(target, measure.args(folder))
    return vim.tbl_extend("force", test, { env = measure.env and measure.env(folder) })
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

---@param language user.langs.Language
---@param target user.langs.Target
function M.debug(language, target)
  debugger.test(language, target)
end

function M.clear_coverage()
  coverage.clear()
end

---@param language user.langs.Language
function M.rerun(language)
  command.rerun(language)
end

---@param language user.langs.Language
function M.toggle_output(language)
  output.toggle(sessions.of(language))
end

return M
