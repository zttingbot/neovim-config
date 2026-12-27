---What to debug in Lua: the current file or the test at the cursor.
---
---`lua/plugins/debug/local-lua-debugger.lua` starts the debugger for these, and
---`lua/langs/providers/lua/scripts/run_debugged.lua` runs the code in it.

local arguments = require("langs.providers.lua.arguments")

---Quote an argument for `sh`, which the debugger starts whatever `'shell'` is.
---@param arg string
---@return string
local function quote(arg)
  return "'" .. arg:gsub("'", [['\'']]) .. "'"
end

---@return string
local function launcher()
  return vim.api.nvim_get_runtime_file("lua/langs/providers/lua/scripts/run_debugged.lua", false)[1]
end

---@param file user.lua.File
---@param args string[]
---@return table
local function settings(file, args)
  return {
    cwd = file.cwd,
    program = { command = args[1] },
    args = vim.tbl_map(quote, vim.list_slice(args, 2)),
    -- Don't step into the launcher when the code ends.
    ignorePatterns = { "/run_debugged%.lua$" },
  }
end

---@type user.langs.Debug
return {
  type = "lua-local",

  ---The current file, from the project's folder, as running it does.
  ---@param file user.lua.File
  unit = function(file)
    return settings(file, arguments.run(file, launcher()))
  end,

  ---Only one test or group.
  ---@param file user.lua.File
  test = function(file)
    return settings(file, arguments.test(file, {}, launcher()))
  end,
}
