---Python: what to run, test and debug. Only debugging needs a plugin.
---
---`lua/langs/init.lua` explains the fields and maps the keys. Each other file
---in this folder does one part of the work.
---
---Commands run from the project's folder, whatever Neovim's current directory
---is, with the interpreter that `lua/langs/providers/python/interpreter.lua`
---finds. Tests need pytest in the project's environment, and coverage needs
---pytest-cov too. pytest also runs `unittest` tests.
---@see https://docs.pytest.org/en/stable/how-to/usage.html

local errors = require("langs.providers.python.errors")
local target = require("langs.providers.python.target")

---@param file user.python.File
---@param extra string[]
---@return user.langs.Command
local function test(file, extra)
  -- As a module, so tests can import from the project's folder.
  local args = vim.list_extend({ file.python, "-m", "pytest" }, extra)
  table.insert(args, file.test)
  return { args = args, cwd = file.cwd, title = "pytest" .. (file.test and " " .. file.test or "") }
end

---@param project user.python.File
---@return user.langs.Command
local function test_last_failures(project)
  local command = test(project, { "--last-failed" })
  command.title = "pytest --last-failed"
  return command
end

---@type user.langs.OwnKey[]
local KEYS = {
  -- Runs every test when none failed last time.
  { "<localleader>f", test_last_failures, scope = "project", desc = "Test last failures in %s %s" },
}

---@type user.langs.Language
return {
  name = "Python",
  filetypes = { "python" },
  parser = "python",
  scopes = { cursor = "function or class under cursor", unit = "file", project = "project" },
  target = target.find,
  parse_line = errors.parse_line,
  explain = errors.explain,
  test = test,
  coverage = require("langs.providers.python.coverage"),
  debug = require("langs.providers.python.debug"),
  keys = KEYS,

  ---@param file user.python.File
  run = function(file)
    return { args = { file.python, file.arg }, cwd = file.cwd, title = "python " .. file.arg }
  end,
}
