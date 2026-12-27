---Choosing what runs Lua code: the project's Lua or Neovim.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

---@param path string
---@return string[]
local function find(path)
  return n.exec_lua(function(file)
    return require("langs.providers.lua.interpreter").find(file)
  end, path)
end

---Interpreter of the first file in a new project.
---@param files { [1]: string, [2]: string }[] path and content
---@return string[]
local function find_in_project(files)
  return find(vim.fs.joinpath(config.open_project(files), files[1][1]))
end

t.describe("Lua interpreter", function()
  t.before_each(config.start)

  t.it("is `lua` in a project that doesn't use Neovim", function()
    t.eq({ "lua" }, find_in_project({ { "main.lua", 'print("hi")' } }))
    t.eq({ "lua" }, find_in_project({ { "spec/a_spec.lua", 'require("a")' }, { "lua/a.lua", "return {}" } }))
  end)

  t.it("isn't Neovim because of a comment, a string or another `vim`", function()
    for _, code in ipairs({
      "-- like vim.fn.getcwd()",
      "--[[\nvim.fn.getcwd()\n]]",
      'print("vim.fn.getcwd()")',
      "local editors = {}\nprint(editors.vim.name)",
    }) do
      t.eq({ "lua" }, find_in_project({ { "main.lua", code } }), code)
    end
  end)

  t.it("is the project's own `lua` when it has one", function()
    local dir = config.open_project({ { "src/main.lua", 'print("hi")' }, { "lua", "#!/bin/sh" } })
    t.eq(1, n.fn.setfperm(dir .. "/lua", "rwxr-xr-x"))
    t.eq({ dir .. "/lua" }, find(dir .. "/src/main.lua"))
  end)

  t.it("is the nearest `lua` that can run", function()
    local dir = config.open_project({
      { "a/b/main.lua", 'print("hi")' },
      { "lua", "#!/bin/sh" },
      { "a/lua", "#!/bin/sh" },
      { "a/b/lua", "Not a program." },
    })
    local file = dir .. "/a/b/main.lua"
    t.eq({ "lua" }, find(file))
    t.eq(1, n.fn.setfperm(dir .. "/lua", "rwxr-xr-x"))
    t.eq({ dir .. "/lua" }, find(file))
    t.eq(1, n.fn.setfperm(dir .. "/a/lua", "rwxr-xr-x"))
    t.eq({ dir .. "/a/lua" }, find(file))
  end)

  t.it("is Neovim for a file that uses `vim`", function()
    for _, code in ipairs({
      "print(vim.version())",
      'print(vim["fn"].getcwd())',
      'local separator = "--"; print(vim.fn.getcwd())',
    }) do
      t.eq({ "nvim", "-l" }, find_in_project({ { "main.lua", code } }), code)
    end
  end)

  t.it("is Neovim for a plugin's spec that doesn't use `vim` itself", function()
    local spec = { "spec/a_spec.lua", 'require("a.b")' }
    t.eq({ "nvim", "-l" }, find_in_project({ spec, { "lua/a/b.lua", "return vim.fn.getcwd()" } }))
  end)
end)
