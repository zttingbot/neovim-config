---Python: what its keys run. `lua/langs/types.lua` explains every field.

local python = require("langs.adapters.python")

---@type user.langs.Language
return {
  name = "Python",
  filetypes = { "python" },
  scopes = { cursor = "function or class under cursor", unit = "file", project = "project" },

  run = python.run,
  debug = python.debug,

  test_tools = { python.django, python.pytest },

  -- `python` is the project's own interpreter, which `find_program` finds.
  servers = {
    {
      name = "Django",
      files = { "manage.py" },
      contains = "django",
      command = { "python", "manage.py", "runserver" },
    },
    {
      name = "FastAPI",
      -- The Python files are those where `fastapi dev` looks for the app.
      files = {
        "pyproject.toml",
        "requirements.txt",
        "app/main.py",
        "app/app.py",
        "app/api.py",
        "main.py",
        "app.py",
        "api.py",
      },
      contains = "fastapi",
      command = { "python", "-m", "fastapi", "dev" },
    },
  },
  find_program = python.find_program,

  keys = {
    -- Runs every test when none failed last time.
    { "<localleader>f", python.test_last_failures, scope = "project", desc = "Test last failures in %s %s" },
  },

  -- How the adapter reads code and output.
  parser = "python",
  target = python.target,
  parse_line = python.parse_line,
  explain = python.explain,
}
