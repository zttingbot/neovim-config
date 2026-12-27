---Rules that every language in `lua/langs/languages/` and its adapter follow,
---so that the same file and cursor always give the same command. A new language
---only needs a sample here, whatever it can do.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

---Fields the engine knows, and the type of each.
local FIELDS = {
  name = "string",
  filetypes = "table",
  parser = "string",
  scopes = "table",
  target = "function",
  parse_line = "function",
  explain = "function",
  build = "function",
  run = "function",
  debug = "table",
  test_tools = "table",
  servers = "table",
  find_program = "function",
  keys = "table",
}
local REQUIRED = { "name", "filetypes", "scopes", "target", "parse_line" }

---A file with a test on its second to last line, if the language has tests.
---@type table<string, { [1]: string, [2]: string }[]>
local SAMPLES = {
  go = {
    { "a_test.go", 'package a\n\nimport "testing"\n\nfunc TestA(t *testing.T) {\n\tt.Log("a")\n}' },
    { "go.mod", "module example.com/app\n\ngo 1.21" },
  },
  lua = { { "spec/a_spec.lua", 'it("a", function()\n  print("a")\nend)' } },
  python = { { "test_a.py", "def test_a():\n    print('a')\n    pass" }, { "pyproject.toml", "" } },
}

---@return string[]
local function languages()
  return vim.tbl_map(function(name)
    return (name:gsub("%.lua$", ""))
  end, vim.fn.readdir("lua/langs/languages"))
end

---Modules that the Lua files in a folder load.
---@param folder string
---@return string[] as `<file>: <module>`
local function loaded_modules(folder)
  local found = {}
  for name in vim.fs.dir(folder, { depth = math.huge }) do
    if vim.endswith(name, ".lua") then
      local text = table.concat(vim.fn.readfile(vim.fs.joinpath(folder, name)), "\n")
      for module in text:gmatch("require%(?%s*[\"']([^\"']+)") do
        table.insert(found, name .. ": " .. module)
      end
    end
  end
  return found
end

---Whether a file in `lua/langs/` loads something that it shouldn't know.
---@param entry string as `<file>: <module>`
---@return boolean
local function crosses_a_boundary(entry)
  local file, module = entry:match("^(.-): (.*)$")
  local language = file:match("^adapters/(%w+)/") or file:match("^languages/(%w+)%.lua$")
  if not language then
    return module:find("^langs%.adapters") ~= nil or module:find("^langs%.languages") ~= nil
  elseif file:find("/scripts/", 1, true) then
    -- These run outside this Neovim, with modules of their own.
    return false
  end
  local adapter = "langs.adapters." .. language
  return module ~= adapter and not vim.startswith(module, adapter .. ".")
end

t.describe("languages", function()
  t.it("and the engine don't load each other", function()
    t.eq({}, vim.tbl_filter(crosses_a_boundary, loaded_modules("lua/langs")))
  end)

  for _, name in ipairs(languages()) do
    t.describe(name, function()
      t.before_each(config.start)

      t.it("defines only fields that the engine knows", function()
        local types = n.exec_lua(function(language_name)
          return vim.tbl_map(type, require("langs.languages." .. language_name))
        end, name)
        for field, kind in pairs(types) do
          t.eq(FIELDS[field], kind, field)
        end
        for _, field in ipairs(REQUIRED) do
          assert(types[field], "no " .. field)
        end
      end)

      t.it("gives the same commands every time, and changes nothing", function()
        local parser = n.exec_lua(function(language_name)
          return require("langs.languages." .. language_name).parser
        end, name)
        if parser then
          config.need_parsers(parser)
        end
        config.open_project(assert(SAMPLES[name], "no sample"))
        n.command("$-1")
        n.command("normal! $")
        local result = n.exec_lua(function(language_name)
          local resolver = require("langs.engine.resolver")
          local language = require("langs.languages." .. language_name)

          ---What a language must leave alone.
          local function state()
            return {
              buffers = vim.api.nvim_list_bufs(),
              windows = vim.api.nvim_list_wins(),
              channels = #vim.api.nvim_list_chans(),
              cursor = vim.api.nvim_win_get_cursor(0),
              modified = vim.bo.modified,
              messages = vim.fn.execute("messages"),
              files = vim.fn.readdir(vim.fn.expand("%:p:h")),
              list = vim.fn.getqflist({ id = 0 }).id,
            }
          end

          ---Everything the language answers for the current buffer.
          local function plan()
            local answers = {}
            for scope in pairs(language.scopes) do
              local target = assert(resolver.find_target(language, scope))
              local answer = { target = target }
              answer.build = language.build and language.build(target)
              answer.run = language.run and language.run(target)
              local tool, debug = target.test_tool, language.debug
              answer.test = tool and tool.test(target, {})
              local coverage = tool and tool.coverage
              answer.coverage = coverage and coverage.args("/folder")
              answer.env = coverage and coverage.env and coverage.env("/folder")
              answer.debug_unit = debug and debug.unit(target)
              answer.debug_test = debug and scope == "cursor" and debug.test(target) or nil
              for i, key in ipairs(language.keys or {}) do
                answer["key" .. i] = key.scope == scope and key[2](target) or nil
              end
              answers[scope] = answer
            end
            return answers
          end

          -- Unsaved, so that saving would show.
          vim.api.nvim_buf_set_lines(0, -1, -1, false, { "" })
          local before = state()
          local first, second = plan(), plan()
          return {
            same = vim.deep_equal(first, second),
            before = before,
            after = state(),
            has_answers = next(first) ~= nil,
          }
        end, name)
        t.eq(true, result.same)
        t.eq(true, result.has_answers)
        t.eq(result.before, result.after)
        config.expect_no_errors()
      end)
    end)
  end
end)
