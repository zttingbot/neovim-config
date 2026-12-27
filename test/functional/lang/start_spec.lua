---Commands that can't start, because something is missing or a file can't be
---saved.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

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

---@param text string
local function expect_message(text)
  t.retry(nil, 5000, function()
    local messages = n.exec_capture("messages")
    assert(messages:find(text, 1, true), ("no %q in: %s"):format(text, messages))
  end)
end

t.describe("language command", function()
  t.before_each(config.start)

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
