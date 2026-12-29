---Installs everything the tests need, and fails unless all of it is there.
---
---`.github/workflows/ci.yml` runs this after `init.lua`, which has installed
---the plugins by then. An error here must end in a failing exit code, so run it
---as `nvim --headless "+luafile .github/scripts/install.lua" +cquit`.
---
---The installers report most failures only as messages. So this checks what is
---installed instead of trusting that they finished.

local TIMEOUT = 8 * 60 * 1000

---@param kind string
---@param names string[]
---@param is_installed fun(name: string): boolean
local function expect_installed(kind, names, is_installed)
  local missing = vim.tbl_filter(function(name)
    return not is_installed(name)
  end, names)
  if #missing > 0 then
    table.sort(missing)
    error(("%s not installed: %s"):format(kind, table.concat(missing, ", ")), 0)
  end
end

local function check_plugins()
  local plugins = require("lazy.core.config").plugins
  expect_installed("Plugins", vim.tbl_keys(plugins), function(name)
    -- A plugin whose checkout or build failed counts as installed too.
    return plugins[name]._.installed and not require("lazy.core.plugin").has_errors(plugins[name])
  end)
end

local function install_parsers()
  local parsers = require("core.parsers")
  local ok = require("nvim-treesitter").install(parsers):wait(TIMEOUT)
  -- Neovim ignores folders that didn't exist when it started, as this one on a
  -- first install.
  vim.opt.runtimepath:prepend(vim.fn.stdpath("data") .. "/site")
  -- Unknown names are skipped without failing.
  expect_installed("Parsers", parsers, function(name)
    return vim.treesitter.language.add(name) == true and vim.treesitter.query.get(name, "highlights") ~= nil
  end)
  if not ok then
    error("Installing the parsers failed", 0)
  end
end

local function install_tools()
  local finished = false
  vim.api.nvim_create_autocmd("User", {
    group = vim.api.nvim_create_augroup("user_ci_install", { clear = true }),
    pattern = "MasonToolsUpdateCompleted",
    desc = "Notice that the tools finished installing",
    callback = function()
      finished = true
    end,
  })
  -- Loading it starts the install. `:MasonToolsInstallSync` would start a
  -- second one and hang.
  require("lazy").load({ plugins = { "mason-tool-installer.nvim" } })
  -- An unknown name stops the install without the event.
  vim.wait(TIMEOUT, function()
    return finished
  end)

  local tools = require("core.tools")
  local names = vim.iter({ tools.servers, tools.formatters, tools.linters, tools.debuggers }):flatten():totable()
  local packages = require("mason-lspconfig").get_mappings().lspconfig_to_package
  local registry = require("mason-registry")
  expect_installed("Tools", names, function(name)
    return registry.is_installed(packages[name] or name)
  end)
  if not finished then
    error("Installing the tools didn't finish", 0)
  end
end

check_plugins()
install_parsers()
install_tools()
vim.cmd("qall!")
