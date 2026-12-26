---Python: what to run, test and debug. Only debugging needs a plugin.
---
---`lua/langs/init.lua` explains the fields and maps the keys. Each other file in
---this folder does one part of the work.
---
---Commands run from the project's folder, whatever Neovim's current directory
---is, with the interpreter that `lua/langs/providers/python/interpreter.lua` finds. Tests
---need pytest in the project's environment, and coverage needs pytest-cov too.
---pytest also runs `unittest` tests.
---@see https://docs.pytest.org/en/stable/how-to/usage.html

local actions = require("langs.actions")
local errors = require("langs.providers.python.errors")
local target = require("langs.providers.python.target")

---@param language user.langs.Language
---@param project user.python.File
local function test_last_failures(language, project)
  local args = language.test(project, { "--last-failed" })
  actions.start(language, project, args, "pytest --last-failed")
end

---@type user.langs.Key[]
local KEYS = {
  -- Runs every test when none failed last time.
  { "<localleader>f", test_last_failures, scope = "project", desc = "Test last failures in %s %s" },
}

---@type user.langs.Language
return {
  name = "Python",
  filetypes = target.filetypes,
  scopes = { cursor = "function or class under cursor", unit = "file", project = "project" },
  target = target.find,
  parse_line = errors.parse_line,
  explain = errors.explain,
  coverage = require("langs.providers.python.coverage"),
  debug = require("langs.providers.python.debug").test,
  keys = KEYS,

  ---@param file user.python.File
  run = function(file)
    return { file.python, file.arg }, "python " .. file.arg
  end,

  ---@param file user.python.File
  ---@param extra string[]
  test = function(file, extra)
    -- As a module, so tests can import from the project's folder.
    local args = vim.list_extend({ file.python, "-m", "pytest" }, extra)
    table.insert(args, file.test)
    return args, "pytest" .. (file.test and " " .. file.test or "")
  end,
}
