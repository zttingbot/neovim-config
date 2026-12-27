---Keys that every language shares, and languages that can do less or more.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

---Keys and descriptions of the language commands in the current buffer.
---@return table<string, string>
local function language_keys()
  local keys = {}
  for _, map in ipairs(n.api.nvim_buf_get_keymap(0, "n")) do
    if vim.startswith(map.lhs, "\\") then
      keys[map.lhs:sub(2)] = map.desc
    end
  end
  return keys
end

t.describe("language keys", function()
  t.before_each(config.start)

  t.it("maps the same keys in Go, Lua and Python, except to build, serve and their own", function()
    n.command("enew | setfiletype go")
    local go = language_keys()
    t.eq("Build Go package", go.b)
    t.eq("Test Go function under cursor", go.t)
    n.command("enew | setfiletype lua")
    local lua = language_keys()
    n.command("enew | setfiletype python")
    local python = language_keys()
    t.eq("Test Python function or class under cursor", python.t)

    t.eq("Test Go package for data races", go.P)
    t.eq("Test last failures in Python project", python.f)
    t.eq(nil, go.f)
    t.eq(nil, python.P)

    t.eq("Serve Python project", python.s)
    t.eq(nil, go.s)

    go.b, go.B, go.P, python.f, python.s = nil, nil, nil, nil, nil
    local function letters(keys)
      local list = vim.tbl_keys(keys)
      table.sort(list)
      return list
    end
    t.eq(letters(go), letters(python))
    t.eq(letters(go), letters(lua))
  end)

  t.it("maps only what a language can do, and runs it", function()
    config.open_project({ { "a.txt", "" } })
    n.exec_lua(function()
      require("langs").attach({
        name = "Text",
        filetypes = { "text" },
        scopes = { unit = "file" },
        target = function(context)
          return context.scope == "unit" and { cwd = "/" } or nil
        end,
        parse_line = function() end,
        run = function()
          return { args = { "echo", "ran", "it's" }, cwd = "/" }
        end,
        -- There is no word for the scopes of the other test keys.
        test_tools = {
          {
            name = "true",
            root = vim.fs.dirname,
            test = function()
              return { args = { "true" }, cwd = "/" }
            end,
          },
        },
      })
    end)
    t.eq({
      R = "Run Text file with arguments",
      l = "Rerun last command",
      o = "Toggle output",
      p = "Test Text file",
      r = "Run Text file",
    }, language_keys())
    n.feed([[\R'two  words' "$HOME"<CR>]])
    lang.expect_output("ran it's two  words /")
  end)
end)
