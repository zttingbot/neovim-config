---Choosing which of a language's servers fits the project.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

t.describe("language resolver", function()
  t.before_each(config.start)

  t.it("serves a project with the first server that fits it", function()
    local dir = config.open_project({
      { "src/a.txt", "" },
      { "one.toml", "for another tool" },
      { "conf/two.toml", "" },
      { "three.toml", "" },
    })
    n.exec_lua(function()
      require("langs").attach({
        name = "Text",
        filetypes = { "text" },
        scopes = { project = "project" },
        target = function(context)
          return { path = context.path, cwd = "/" }
        end,
        parse_line = function() end,
        find_program = function(name)
          return name == "say" and "echo" or name
        end,
        servers = {
          { name = "One", files = { "one.toml" }, contains = "serve", command = { "say", "one" } },
          -- In the folder above `conf`, not in `conf`.
          { name = "Two", files = { "missing", "conf/two.toml" }, command = { "sh", "-c", "echo two in $PWD" } },
          { name = "Three", files = { "three.toml" }, command = { "say", "three" } },
        },
      })
    end)
    n.feed([[\s]])
    lang.expect_output("two in " .. dir)

    vim.fn.writefile({ "[serve]" }, dir .. "/one.toml")
    n.feed([[\s]])
    lang.expect_output("one")
  end)
end)
