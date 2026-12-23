---What to debug in Go: the current package or the test at the cursor.
---
---`lua/plugins/debug/delve.lua` starts Delve for these.

local target = require("lang.go.target")

local M = {}

---@param pkg user.go.Package
---@param mode "debug"|"test"
---@param name string
---@param args? string[] arguments to the program or test binary
---@return dap.Configuration
local function configuration(pkg, mode, name, args)
  return {
    type = "go",
    request = "launch",
    name = name,
    mode = mode,
    program = pkg.arg,
    args = args,
    -- Build from the module, wherever Neovim's current directory is.
    dlvCwd = pkg.cwd,
    -- The same folders as `go run` and `go test`.
    cwd = mode == "test" and pkg.dir or pkg.cwd,
  }
end

---Debugs the current package, or its tests from a test file. A callable table,
---so nvim-dap looks at the current file on every start.
---@type dap.Configuration
local current_package = setmetatable({ type = "go", request = "launch", name = "Current package" }, {
  __call = function(self)
    local pkg = target.current_package()
    if not pkg then
      return { type = self.type, request = self.request, name = self.name, program = require("dap").ABORT }
    end
    local is_test = vim.endswith(vim.api.nvim_buf_get_name(0), "_test.go")
    return configuration(pkg, is_test and "test" or "debug", self.name)
  end,
})

---What `<leader>dc` offers in a Go file.
---@type dap.Configuration[]
M.configurations = { current_package }

---Debug only the test, benchmark, fuzz test or example at the cursor.
function M.test_at_cursor()
  local args = target.current_test_args("-test.")
  local pkg = args and target.current_package()
  if pkg then
    table.insert(args, "-test.v")
    require("dap").run(configuration(pkg, "test", "Test at cursor", args))
  end
end

return M
