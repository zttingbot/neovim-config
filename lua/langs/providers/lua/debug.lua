---What to debug in Lua: the current file or the test at the cursor.
---
---`lua/plugins/debug/local-lua-debugger.lua` starts the debugger for these, and
---`lua/langs/providers/lua/scripts/run_debugged.lua` runs the code in it.

local target = require("langs.providers.lua.target")

local M = {}

---Quote an argument for `sh`, which the debugger starts whatever `'shell'` is.
---@param arg string
---@return string
local function quote(arg)
  return "'" .. arg:gsub("'", [['\'']]) .. "'"
end

---@param file user.lua.File
---@param args string[] command to debug, which starts with the interpreter
---@param name string
---@return dap.Configuration
local function configuration(file, args, name)
  local launcher = vim.api.nvim_get_runtime_file("lua/langs/providers/lua/scripts/run_debugged.lua", false)[1]
  args = vim.list_slice(args)
  table.insert(args, #file.interpreter + 1, launcher)
  return {
    type = "lua-local",
    request = "launch",
    name = name,
    cwd = file.cwd,
    program = { command = args[1] },
    args = vim.tbl_map(quote, vim.list_slice(args, 2)),
    -- Don't step into the launcher when the code ends.
    ignorePatterns = { "/run_debugged%.lua$" },
  }
end

---Debugs the current file from the project's folder, as running it does. A
---callable table, so nvim-dap looks at the current file on every start.
---@type dap.Configuration
local current_file = setmetatable({ type = "lua-local", request = "launch", name = "Current file" }, {
  __call = function(self)
    local file = target.find("unit")
    if not file then
      return { type = self.type, request = self.request, name = self.name, program = require("dap").ABORT }
    end
    return configuration(file, target.run_command(file), self.name)
  end,
})

---What `<leader>dc` offers in a Lua file.
---@type dap.Configuration[]
M.configurations = { current_file }

---Debug only one test or group.
---@param file user.lua.File
function M.test(file)
  require("dap").run(configuration(file, target.test_command(file, {}), "Test at cursor"))
end

return M
