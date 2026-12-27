---Rules that every language in `lua/langs/providers/` follows, so that the same
---file and cursor always give the same command. A new language only needs a
---sample here.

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
  test = "function",
  coverage = "table",
  debug = "table",
  keys = "table",
}
local REQUIRED = { "name", "filetypes", "scopes", "target", "parse_line" }

---A file with a test on its second to last line, by language.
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
  return vim.fn.readdir("lua/langs/providers")
end

---Modules that the Lua files in a folder load.
---@param folder string
---@param depth integer
---@return string[] as `<file>: <module>`
local function loaded_modules(folder, depth)
  local found = {}
  for name in vim.fs.dir(folder, { depth = depth }) do
    if vim.endswith(name, ".lua") then
      local text = table.concat(vim.fn.readfile(vim.fs.joinpath(folder, name)), "\n")
      for module in text:gmatch("require%(?%s*[\"']([^\"']+)") do
        table.insert(found, name .. ": " .. module)
      end
    end
  end
  return found
end

t.describe("language providers", function()
  t.it("and the engine don't load each other", function()
    local wrong = vim.tbl_filter(function(entry)
      return entry:find(": langs%.providers") ~= nil
    end, loaded_modules("lua/langs", 1))
    for _, language in ipairs(languages()) do
      vim.list_extend(
        wrong,
        vim.tbl_filter(function(entry)
          local module = entry:match(": (.*)$")
          local is_own = vim.startswith(module, "langs.providers." .. language .. ".")
          -- Scripts run outside this Neovim, with modules of their own.
          return not is_own and not vim.startswith(entry, "scripts/")
        end, loaded_modules("lua/langs/providers/" .. language, 2))
      )
    end
    t.eq({}, wrong)
  end)

  for _, language in ipairs(languages()) do
    t.describe(language, function()
      t.before_each(config.start)

      t.it("defines only fields that the engine knows", function()
        local types = n.exec_lua(function(name)
          return vim.tbl_map(type, require("langs.providers." .. name))
        end, language)
        for field, kind in pairs(types) do
          t.eq(FIELDS[field], kind, field)
        end
        for _, field in ipairs(REQUIRED) do
          assert(types[field], "no " .. field)
        end
      end)

      t.it("gives the same commands every time, and changes nothing", function()
        config.need_parsers(language)
        config.open_project(assert(SAMPLES[language], "no sample"))
        n.command("$-1")
        n.command("normal! $")
        local result = n.exec_lua(function(name)
          local context = require("langs.context")
          local provider = require("langs.providers." .. name)

          ---What a provider must leave alone.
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

          ---Everything the provider answers for the current buffer.
          local function plan()
            local answers = {}
            for scope in pairs(provider.scopes) do
              local target = assert(context.find_target(provider, scope))
              local answer = { target = target, run = provider.run(target), test = provider.test(target, {}) }
              answer.build = provider.build and provider.build(target)
              answer.coverage = provider.coverage.args("/folder")
              answer.env = provider.coverage.env and provider.coverage.env("/folder")
              answer.debug_unit = provider.debug.unit(target)
              answer.debug_test = scope == "cursor" and provider.debug.test(target) or nil
              for i, key in ipairs(provider.keys or {}) do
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
            has_test = first.cursor ~= nil,
          }
        end, language)
        t.eq(true, result.same)
        t.eq(true, result.has_test)
        t.eq(result.before, result.after)
        config.expect_no_errors()
      end)
    end)
  end
end)
