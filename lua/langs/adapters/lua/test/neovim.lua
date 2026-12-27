---Neovim's own test framework, which `make test` runs, as in this config.
---
---It downloads itself, and only needs a Makefile that includes its rules.
---@see :help dev-test-plugin

---LuaCov and the debugger can't be used. They follow the process they start in,
---but this framework has its own runner, and its tests usually drive a second
---Neovim. Installing busted doesn't help: these tests are written for this
---framework.
---@type user.lua.TestTool
local M = { name = "make test" }

---Folder whose Makefile runs the tests, by the variable that chooses the
---framework's version.
function M.root(path)
  return vim.fs.root(path, function(name, dir)
    local makefile = vim.fs.joinpath(dir, name)
    return name == "Makefile"
      and vim.fn.filereadable(makefile) == 1
      and vim.iter(io.lines(makefile)):any(function(line)
        return vim.startswith(line, "NVIM_TEST_VERSION")
      end)
  end)
end

---Quote a value for the Makefile, which puts it in double quotes for `sh`.
---@param value string
---@return string
local function quote(value)
  return (value:gsub('[\\"$`]', "\\%0"):gsub("%$", "$$"))
end

function M.test(file)
  local args = { "make", "test" }
  if file.test then
    table.insert(args, "TEST_FILE=" .. quote(file.test))
  end
  if file.filter then
    table.insert(args, "TEST_FILTER=" .. quote(file.filter))
  end
  return { args = args, cwd = file.cwd, title = "make test" .. (file.test and " " .. file.test or "") }
end

function M.debug_arguments()
  return nil, "Debugging only works with busted tests, but these run with `make test`"
end

return M
