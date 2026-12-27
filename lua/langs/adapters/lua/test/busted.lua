---busted, the usual test framework for Lua, and LuaCov, which measures
---coverage.
---
---busted runs the tests in the process it starts in, so LuaCov and the debugger
---can follow them. `lua/langs/adapters/lua/interpreter.lua` says how to install
---both.
---@see https://lunarmodules.github.io/busted/

local interpreter = require("langs.adapters.lua.interpreter")

---@type user.lua.TestTool
local M = { name = "busted" }

---@param name string
---@return string path of a file in `lua/langs/adapters/lua/scripts/`
local function script(name)
  return vim.api.nvim_get_runtime_file("lua/langs/adapters/lua/scripts/" .. name, false)[1]
end

---The project's folder, or the file's own outside a project, so this fits every
---project.
---@param path string
---@return string
function M.root(path)
  return vim.fs.root(path, ".busted")
    or vim.fs.root(path, function(name)
      return vim.endswith(name, ".rockspec")
    end)
    or vim.fs.root(path, function(name, dir)
      return name == "spec" and vim.fn.isdirectory(vim.fs.joinpath(dir, name)) == 1
    end)
    or vim.fs.dirname(path)
end

---@param file user.lua.File
---@param extra string[]
---@param launcher? string script that runs busted, instead of the interpreter
---@return string[]
local function arguments(file, extra, launcher)
  local args = interpreter.find(file.path)
  table.insert(args, launcher)
  -- `--ignore-lua`, because the project's `.busted` may switch to another
  -- interpreter. `--verbose` adds tracebacks, which name the line of the test
  -- when the error is in the code it calls.
  vim.list_extend(args, { script("run_busted.lua"), "--ignore-lua", "--verbose" })
  vim.list_extend(args, extra)
  if file.filter then
    table.insert(args, "--filter=" .. file.filter)
  end
  -- Without a file, busted runs what `.busted` says, or else `spec/`.
  table.insert(args, file.test)
  return args
end

---Test the file, or the project when `file.test` isn't set. `file.filter`
---leaves out other tests.
---@param file user.lua.File
---@param extra string[] more arguments for busted
---@return user.langs.Command
function M.test(file, extra)
  local title = "busted" .. (file.test and " " .. file.test or "")
  return { args = arguments(file, extra), cwd = file.cwd, title = title }
end

---The command that `test` runs, but started by the launcher.
---@param file user.lua.File
---@param launcher string
---@return string[]
function M.debug_arguments(file, launcher)
  return arguments(file, {}, launcher)
end

---@param folder string
---@return string
local function report_in(folder)
  return vim.fs.joinpath(folder, "report")
end

---@type user.langs.Coverage
M.coverage = {
  args = function()
    return { "--coverage", "--coverage-config-file=" .. script("luacov_config.lua") }
  end,

  ---Keeps LuaCov's files out of the project.
  env = function(folder)
    return { NVIM_LUACOV_REPORT = report_in(folder), NVIM_LUACOV_STATS = vim.fs.joinpath(folder, "stats") }
  end,

  ---The reporter in `lua/langs/adapters/lua/scripts/luacov_config.lua` writes
  ---each line as `12:1:src/app.lua`: line 12 of that file ran. A 0 means it was
  ---missed.
  ---@param file user.lua.File
  read = function(file, folder)
    local report = report_in(folder)
    -- A run without LuaCov writes none.
    if vim.fn.filereadable(report) == 0 then
      return
    end
    local lines = {}
    for _, line in ipairs(vim.fn.readfile(report)) do
      local lnum, ran, name = line:match("^(%d+):([01]):(.+)$")
      if lnum then
        local path = vim.fs.normalize(vim.startswith(name, "/") and name or vim.fs.joinpath(file.cwd, name))
        lines[path] = lines[path] or {}
        -- A file may be loaded by two names, such as `./a.lua` and `a.lua`.
        lines[path][tonumber(lnum)] = lines[path][tonumber(lnum)] or ran == "1"
      end
    end
    return lines
  end,
}

return M
