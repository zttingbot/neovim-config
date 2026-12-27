---Measuring coverage, and removing a file's marks when they may be on the wrong
---lines.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

---Cover the current file, in a language that always reports line 1 as missed.
local function cover()
  n.exec_lua(function()
    require("langs").attach({
      name = "Text",
      filetypes = { "text" },
      scopes = { unit = "file" },
      target = function(context)
        return { path = context.path, cwd = "/" }
      end,
      parse_line = function() end,
      test_tools = {
        {
          name = "true",
          root = vim.fs.dirname,
          test = function()
            return { args = { "true" }, cwd = "/" }
          end,
          coverage = {
            args = function() end,
            read = function(target)
              return { [target.path] = { false } }
            end,
          },
        },
      },
    })
  end)
  n.feed([[\cp]])
  t.retry(nil, 5000, function()
    t.eq({ 1 }, lang.marked_lines(false))
  end)
end

t.describe("language coverage", function()
  t.before_each(config.start)

  t.it("is removed when the file changes, until measured again", function()
    config.open_project({ { "a.txt", "one" } })
    cover()
    n.feed("Gotwo<Esc>")
    t.eq({}, lang.marked_lines(false))
    n.command("write")
    n.command("edit")
    t.eq({}, lang.marked_lines(false))
    cover()
  end)

  t.it("is removed when the file is reloaded", function()
    local path = config.open_project({ { "a.txt", "one" } }) .. "/a.txt"
    for _, reload in ipairs({ "checktime", "edit" }) do
      cover()
      vim.fn.writefile({ reload, "one" }, path)
      -- An old time, so only the reload can tell that the file changed.
      assert(vim.uv.fs_utime(path, 1000, 1000))
      n.command("set autoread | " .. reload)
      t.eq(reload, n.fn.getline(1))
      t.eq({}, lang.marked_lines(false))
    end
  end)

  t.it("adds its environment to that of the tests", function()
    config.open_project({ { "a.txt", "one" } })
    n.exec_lua(function()
      require("langs").attach({
        name = "Text",
        filetypes = { "text" },
        scopes = { unit = "file" },
        target = function(context)
          return { path = context.path, cwd = "/" }
        end,
        parse_line = function() end,
        test_tools = {
          {
            name = "sh",
            root = vim.fs.dirname,
            test = function()
              return {
                args = { "sh", "-c", 'echo "$FROM_TEST, $FROM_COVERAGE, $FROM_BOTH"' },
                cwd = "/",
                env = { FROM_TEST = "test", FROM_BOTH = "test" },
              }
            end,
            coverage = {
              args = function() end,
              env = function()
                return { FROM_COVERAGE = "coverage", FROM_BOTH = "coverage" }
              end,
              read = function() end,
            },
          },
        },
      })
    end)
    n.feed([[\cp]])
    lang.expect_output("test, coverage, coverage")
  end)
end)
