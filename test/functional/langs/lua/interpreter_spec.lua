---Choosing what runs Lua code: the project's Lua or Neovim.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

---@param path string
---@return string[]
local function find(path)
  return n.exec_lua(function(file)
    return require("langs.adapters.lua.interpreter").find(file)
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

  t.it("isn't Neovim because of a local variable named `vim`", function()
    for _, code in ipairs({
      'local vim = { name = "x" }\nprint(vim.name)',
      "local vim <const>, b = {}, 1\nif b then print(vim.name) end",
      "local vim\nvim = {}\nprint(vim.name)",
      "local editors = {}\nlocal vim = editors.vim\nprint(vim.name)",
      "local vim = {}\nlocal editor = vim\ndo local vim = vim; print(vim.name) end",
      "local function f(vim) return vim.name end",
      "local f = function(a, vim) return function() return vim.name end end",
      "for vim = 1, 2 do print(vim.name) end",
      "for _, vim in ipairs({}) do print(vim.name) end",
      "repeat local vim = {} until vim.name",
      "local vim = ({})\nprint(vim.name)",
      "local vim = assert({})\nprint(vim.name)",
      "local vim = {}\ndo local vim = assert((vim)); print(vim.name) end",
      "local vim = type(vim)\nprint(vim.name)",
      "local function vim() return vim.name end",
    }) do
      t.eq({ "lua" }, find_in_project({ { "main.lua", code } }), code)
    end
  end)

  t.it("is Neovim when `vim` is only local elsewhere, or a copy of the global", function()
    for _, code in ipairs({
      "do local vim = {} end\nprint(vim.name)",
      "print(vim.name)\nlocal vim = {}",
      "local vim = { name = vim.name }",
      "local function f(vim) end\nprint(vim.name)",
      "for _, vim in ipairs(vim.name) do end",
      "for vim = 1, vim.name do end",
      "local vim = vim\nprint(vim.name)",
      "local vim = _G.vim\nprint(vim.name)",
      'local vim = vim or require("compat")\nprint(vim.name)',
      "local vim = (vim)\nprint(vim.name)",
      "local vim = assert(vim)\nprint(vim.name)",
      'local vim = (assert(_G.vim or nil, "needs Neovim"))\nprint(vim.name)',
    }) do
      t.eq({ "nvim", "-l" }, find_in_project({ { "main.lua", code } }), code)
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
