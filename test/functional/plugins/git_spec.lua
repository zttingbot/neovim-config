---Git status window and hunks.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

---@param dir string
---@param ... string arguments
---@return string
local function git(dir, ...)
  local identity = { "-c", "user.name=test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false" }
  local cmd = vim.list_extend(vim.list_extend({ "git", "-C", dir }, identity), { ... })
  local result = vim.system(cmd, { text = true }):wait()
  assert(result.code == 0, result.stderr)
  return result.stdout
end

---Create a repository whose file has two changed blocks, lines 2 to 3 and line
---8, and wait until gitsigns has found them.
---@return string dir
local function open_repository()
  local lines = {}
  for i = 1, 9 do
    lines[i] = "line " .. i
  end
  -- Opened only when the repository is complete. gitsigns would otherwise
  -- notice the commits later and drop the hunks while it reads them again.
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir)
  vim.fn.writefile(lines, dir .. "/a.txt")
  git(dir, "init", "--quiet")
  git(dir, "add", ".")
  git(dir, "commit", "--quiet", "--message", "first")
  git(dir, "commit", "--quiet", "--message", "second", "--allow-empty")
  n.command("edit " .. dir .. "/a.txt")
  n.api.nvim_buf_set_lines(0, 1, 3, false, { "new 2", "new 3" })
  n.api.nvim_buf_set_lines(0, 7, 8, false, { "new 8" })
  n.command("write")
  t.retry(nil, 10000, function()
    t.eq(2, n.exec_lua("return #(require('gitsigns').get_hunks() or {})"))
  end)
  return dir
end

---@param dir string
---@param want string[] added lines in the index
local function expect_staged(dir, want)
  t.retry(nil, 10000, function()
    local added = {}
    for line in vim.gsplit(git(dir, "diff", "--cached", "--unified=0"), "\n") do
      table.insert(added, line:match("^%+([^+].*)$"))
    end
    t.eq(want, added)
  end)
end

t.describe("git", function()
  t.before_each(config.start)

  t.it("jumps between hunks", function()
    open_repository()
    n.feed("gg]c")
    t.retry(nil, 5000, function()
      t.eq(2, n.fn.line("."))
    end)
    n.feed("]c")
    t.retry(nil, 5000, function()
      t.eq(8, n.fn.line("."))
    end)
    -- Going back stops at the end of a hunk.
    n.feed("[c")
    t.retry(nil, 5000, function()
      t.eq(3, n.fn.line("."))
    end)
  end)

  t.it("stages and unstages a hunk, selected lines or the file", function()
    local dir = open_repository()
    n.feed("8G<Space>hs")
    expect_staged(dir, { "new 8" })
    t.retry(nil, 5000, function()
      t.eq(1, n.exec_lua("return #require('gitsigns').get_hunks()"))
    end)
    n.feed("<Space>hs")
    expect_staged(dir, {})

    n.feed("3GV<Space>hs<Esc>")
    expect_staged(dir, { "new 3" })
    t.retry(nil, 5000, function()
      t.eq(1, n.exec_lua("return require('gitsigns').get_hunks()[1].added.count"))
    end)
    n.feed("<Space>hS")
    expect_staged(dir, { "new 2", "new 3", "new 8" })
  end)

  t.it("resets a hunk, selected lines or the file", function()
    open_repository()
    n.feed("8G<Space>hr")
    t.retry(nil, 5000, function()
      t.eq("line 8", n.fn.getline(8))
    end)
    n.feed("3GV<Space>hr<Esc>")
    t.retry(nil, 5000, function()
      t.eq("line 3", n.fn.getline(3))
    end)
    n.feed("<Space>hR")
    t.retry(nil, 5000, function()
      t.eq("line 2", n.fn.getline(2))
    end)
  end)

  t.it("selects a hunk, and lists hunks in the quickfix list", function()
    local dir = open_repository()
    n.feed("2Gdih")
    t.retry(nil, 5000, function()
      t.eq("line 4", n.fn.getline(2))
    end)
    n.feed("u")
    -- The second looks for the repository from the current directory.
    n.command("cd " .. dir)
    for _, key in ipairs({ "<Space>hq", "<Space>hQ" }) do
      n.command("silent! cclose | call setqflist([])")
      n.feed(key)
      t.retry(nil, 5000, function()
        t.eq(2, #n.fn.getqflist())
      end)
    end
  end)

  t.it("shows a hunk, blame and a diff", function()
    open_repository()
    ---@return integer
    local function floating_count()
      return n.exec_lua(function()
        return #vim.tbl_filter(function(win)
          return vim.api.nvim_win_get_config(win).relative ~= ""
        end, vim.api.nvim_tabpage_list_wins(0))
      end)
    end
    for _, key in ipairs({ "<Space>hp", "<Space>hb" }) do
      n.feed("2G" .. key)
      t.retry(nil, 5000, function()
        t.eq(1, floating_count())
      end)
      -- Moving closes it.
      n.feed("5G")
      t.retry(nil, 5000, function()
        t.eq(0, floating_count())
      end)
    end
    for _, key in ipairs({ "<Space>hd", "<Space>hD" }) do
      n.feed(key)
      t.retry(nil, 5000, function()
        t.eq(2, n.fn.winnr("$"))
        t.eq(1, n.eval("&diff"))
      end)
      n.command("only | diffoff!")
    end
  end)

  t.it("opens the status window on the right", function()
    open_repository()
    n.feed("<Space>gs")
    t.eq("fugitive", n.eval("&filetype"))
    t.eq(2, n.fn.winnr("$"))
    t.eq(2, n.fn.winnr())
    n.feed("gq")
    t.eq(1, n.fn.winnr("$"))
  end)
end)
