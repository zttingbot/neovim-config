---Keys that every language shares, languages that can do less or more, and
---commands of two languages at the same time.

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

t.describe("language engine", function()
  t.before_each(config.start)

  t.it("maps the same keys in Go, Lua and Python, except to build and their own", function()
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

    go.b, go.B, go.P, python.f = nil, nil, nil, nil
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
        test = function()
          return { args = { "true" }, cwd = "/" }
        end,
      })
    end)
    t.eq({
      R = "Run Text file with arguments",
      cc = "Clear coverage",
      l = "Rerun last command",
      o = "Toggle output",
      p = "Test Text file",
      r = "Run Text file",
    }, language_keys())
    n.feed([[\R'two  words' "$HOME"<CR>]])
    lang.expect_output("ran it's two  words /")
  end)

  t.it("runs, shows and reruns the command of the current file's language", function()
    local dir = config.open_project({ { "a.txt", "" }, { "b.txt", "" } })
    local function attach(name)
      n.exec_lua(function(language_name)
        require("langs").attach({
          name = language_name,
          filetypes = { "text" },
          scopes = { unit = "file" },
          target = function()
            return { cwd = "/" }
          end,
          parse_line = function() end,
          run = function()
            return { args = { "sh", "-c", "echo from " .. language_name .. "; sleep 60" }, cwd = "/" }
          end,
        })
      end, name)
    end
    attach("A")
    n.feed([[\r]])
    lang.expect_output("from A")
    n.feed([[\o]])
    t.eq(nil, lang.output())

    n.command("edit " .. dir .. "/b.txt")
    attach("B")
    n.feed([[\r]])
    lang.expect_output("from B")
    n.feed([[\o]])
    t.eq(nil, lang.output())

    n.command("edit " .. dir .. "/a.txt")
    n.feed([[\o]])
    lang.expect_output("from A")
    -- The other language's command didn't stop this one.
    t.eq(
      -1,
      n.exec_lua(function()
        local buf = vim.fn.winbufnr(vim.fn.winnr("$"))
        return vim.fn.jobwait({ vim.b[buf].terminal_job_id }, 0)[1]
      end)
    )
    n.feed([[\o]])
    n.feed([[\l]])
    lang.expect_output("from A")
  end)

  t.it("keeps a language's failures when another language's command ends", function()
    local dir = config.open_project({ { "a.txt", "" }, { "b.txt", "" } })
    ---Run a command in the current buffer and wait until its result is handled.
    local function run(name, code)
      n.exec_lua(function(language_name, exit_code)
        require("langs").attach({
          name = language_name,
          filetypes = { "text" },
          scopes = { unit = "file" },
          target = function()
            return { cwd = "/" }
          end,
          parse_line = function(line)
            return line:find("broken") and { filename = vim.api.nvim_buf_get_name(0), lnum = 1, text = line } or nil
          end,
          run = function()
            local script = ("echo %s broken; exit %d"):format(language_name, exit_code)
            return { args = { "sh", "-c", script }, cwd = "/" }
          end,
        })
        vim.api.nvim_feedkeys(vim.keycode([[\r]]), "x", false)
        for _, channel in ipairs(vim.api.nvim_list_chans()) do
          if channel.mode == "terminal" then
            vim.fn.jobwait({ channel.id }, 10000)
          end
        end
      end, name, code)
    end
    local function failures()
      return n.exec_lua(function()
        return vim.tbl_map(function(item)
          return item.text
        end, vim.fn.getqflist())
      end)
    end

    run("A", 1)
    t.eq({ "A broken" }, failures())
    n.command("edit " .. dir .. "/b.txt")
    run("B", 0)
    t.eq({ "A broken" }, failures())
    run("B", 1)
    t.eq({ "B broken" }, failures())
    n.command("colder")
    t.eq({ "A broken" }, failures())
    n.command("edit " .. dir .. "/a.txt")
    run("A", 0)
    t.eq({}, failures())
  end)
end)
