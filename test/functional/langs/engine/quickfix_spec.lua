---Quickfix lists of two languages at the same time.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("language quickfix list", function()
  t.before_each(config.start)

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
