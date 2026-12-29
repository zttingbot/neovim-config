---First start: lazy.nvim is installed at the commit in `lazy-lock.json`.
---
---Clones a small local repository instead of the real one.

local t = require("test.testutil")

---@param ... string
---@return string
local function git(...)
  local cmd = { "git", "-c", "user.name=test", "-c", "user.email=test@example.com", ... }
  local result = vim.system(cmd):wait()
  assert(result.code == 0, result.stderr)
  return vim.trim(result.stdout)
end

---Create a repository with two commits, whose lazy.nvim prints its version.
---@return string repo
---@return string first commit
local function create_repo()
  local repo = vim.fn.tempname()
  git("init", "--quiet", repo)
  vim.fn.mkdir(repo .. "/lua/lazy", "p")
  for _, version in ipairs({ "locked", "newer" }) do
    vim.fn.writefile(
      { ('return { setup = function() print("%s") end }'):format(version) },
      repo .. "/lua/lazy/init.lua"
    )
    git("-C", repo, "add", ".")
    git("-C", repo, "commit", "--quiet", "--message", version)
  end
  return repo, git("-C", repo, "rev-parse", "HEAD~")
end

---Start Neovim without any plugins installed.
---@param repo string
---@param commit string
---@return vim.SystemCompleted
---@return string lazypath
local function bootstrap(repo, commit)
  local home = vim.fn.tempname()
  vim.fn.mkdir(home .. "/config/nvim", "p")
  vim.fn.writefile({ vim.json.encode({ ["lazy.nvim"] = { commit = commit } }) }, home .. "/config/nvim/lazy-lock.json")
  local result = vim
    .system({ vim.v.progpath, "--headless", "-u", "lua/core/lazy.lua", "+qall" }, {
      env = {
        NVIM_APPNAME = "nvim",
        XDG_CONFIG_HOME = home .. "/config",
        XDG_DATA_HOME = home .. "/data",
        GIT_CONFIG_COUNT = "1",
        GIT_CONFIG_KEY_0 = ("url.file://%s.insteadOf"):format(repo),
        GIT_CONFIG_VALUE_0 = "https://github.com/folke/lazy.nvim.git",
      },
    })
    :wait(20000)
  return result, home .. "/data/nvim/lazy/lazy.nvim"
end

t.describe("first start", function()
  t.it("installs the locked lazy.nvim", function()
    local repo, commit = create_repo()
    local result, lazypath = bootstrap(repo, commit)
    t.eq(0, result.code, result.stderr)
    -- Neovim 0.12 prints to stderr, and 0.13 to stdout.
    t.eq("locked", vim.trim(result.stdout .. result.stderr))
    t.eq(commit, git("-C", lazypath, "rev-parse", "HEAD"))
  end)

  t.it("leaves nothing behind when that fails", function()
    local result, lazypath = bootstrap(create_repo(), ("0"):rep(40))
    t.eq(1, result.code, result.stderr)
    t.eq(nil, vim.uv.fs_stat(lazypath))
  end)
end)
