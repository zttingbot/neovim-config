---Running commands: one at a time in each language, and those that can't start
---because something is missing or a file can't be saved.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

local expect_message = lang.expect_message

---Run a command with `\r`, in a language that has only that key.
---@param args string[]
---@param cwd string
local function run(args, cwd)
  n.exec_lua(function(command)
    require("langs").attach({
      name = "Text",
      filetypes = { "text" },
      scopes = { unit = "file" },
      target = function()
        return { cwd = command.cwd }
      end,
      parse_line = function() end,
      run = function()
        return command
      end,
    })
  end, { args = args, cwd = cwd })
  n.feed([[\r]])
end

t.describe("language command", function()
  t.before_each(config.start)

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

  t.it("stays responsive while a program that ignores signals stops", function()
    config.open_project({ { "a.txt", "" } })
    local elapsed = n.exec_lua(function()
      local runner = require("langs.engine.runner")
      _G.ended = {}
      local function run(name, args)
        runner.start({ name = "Text", filetypes = { "text" } }, function()
          return { args = args, cwd = "/" }
        end, {
          on_end = function(result)
            table.insert(_G.ended, name .. " " .. result.status)
          end,
        })
      end
      run("first", { "sh", "-c", "trap '' HUP TERM; echo ready; while :; do sleep 0.1; done" })
      vim.wait(5000, function()
        return vim.iter(vim.api.nvim_list_bufs()):any(function(buf)
          return vim.list_contains(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "ready")
        end)
      end)
      local before = vim.uv.hrtime()
      run("second", { "echo", "skipped" })
      run("third", { "echo", "replacement" })
      return (vim.uv.hrtime() - before) / 1e6
    end)
    assert(elapsed < 500, ("blocked for %d ms"):format(elapsed))
    lang.expect_output("replacement")
    t.retry(nil, 5000, function()
      t.eq({ "second replaced", "first replaced", "third passed" }, n.exec_lua("return _G.ended"))
    end)
  end)

  t.it("explains that its program or folder is missing", function()
    local dir = config.open_project({ { "a.txt", "" } })
    run({ "no-such-program" }, dir)
    expect_message("Can't find `no-such-program`")
    run({ "echo", "ran" }, dir .. "/missing")
    expect_message(("Can't find the folder `%s/missing`"):format(dir))
    t.eq(nil, lang.output())
  end)

  t.it("that can't start leaves the running one alone, and isn't rerun", function()
    local dir = config.open_project({ { "a.txt", "" } })
    run({ "sh", "-c", "echo started $$; sleep 60" }, dir)
    lang.expect_output("started")
    local before = lang.output()
    run({ "no-such-program" }, dir)
    expect_message("Can't find `no-such-program`")
    t.eq(before, lang.output())
    t.eq(
      -1,
      n.exec_lua(function()
        local buf = vim.fn.winbufnr(vim.fn.winnr("$"))
        return vim.fn.jobwait({ vim.b[buf].terminal_job_id }, 0)[1]
      end)
    )

    n.feed([[\l]])
    t.retry(nil, 10000, function()
      local output = lang.output() or ""
      assert(output:find("started", 1, true) and output ~= before, output)
    end)
  end)

  t.it("explains that its folder disappeared while the last one stopped", function()
    local dir = config.open_project({ { "a.txt", "" }, { "gone/b.txt", "" } })
    run({ "sh", "-c", "trap '' HUP TERM; echo ready; while :; do sleep 0.1; done" }, dir)
    lang.expect_output("ready")
    run({ "echo", "ran" }, dir .. "/gone")
    -- Handle the key first, so that the folder still exists when it is pressed.
    n.poke_eventloop()
    t.eq("", n.exec_capture("messages"))
    t.eq(0, vim.fn.delete(dir .. "/gone", "rf"))
    expect_message(("Can't find the folder `%s/gone`"):format(dir))
  end)

  t.it("doesn't run on old code when a file can't be saved", function()
    local dir = config.open_project({ { "a.txt", "old" } })
    n.api.nvim_buf_set_lines(0, 0, -1, false, { "new" })
    n.command("set readonly")
    run({ "cat", "a.txt" }, dir)
    expect_message("Couldn't save, so nothing ran")
    t.eq(nil, lang.output())
    t.eq({ "old" }, vim.fn.readfile(dir .. "/a.txt"))

    n.command("set noreadonly")
    n.feed([[\r]])
    lang.expect_output("new")
  end)
end)
