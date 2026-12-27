---Debugs what a language says, with nvim-dap.
---
---The work is split the same way in every language:
---
---  - The language decides what to debug, so that debugging and testing agree
---    on the test at the cursor, the project's folder and the interpreter.
---    Plugins for one language can often find the test too; that isn't used.
---  - The specs in `lua/plugins/debug/` add its debugger to nvim-dap, with
---    these functions.
---  - nvim-dap does the debugging: breakpoints, stepping and its windows.

local context = require("langs.context")
local files = require("langs.files")

local M = {}

---@param language user.langs.Language
---@param name string
---@param settings table
---@return dap.Configuration
local function configuration(language, name, settings)
  return vim.tbl_extend("force", { type = language.debug.type, request = "launch", name = name }, settings)
end

---Debugs the current file or package, as running it does. A callable table, so
---nvim-dap looks at the current file on every start.
---@param language user.langs.Language
---@return dap.Configuration
function M.current(language)
  local name = "Current " .. language.scopes.unit
  return setmetatable(configuration(language, name, {}), {
    __call = function()
      local target = context.find_target(language, "unit")
      -- What to debug may depend on the code, which is read from disk.
      if not target or not files.save(language.filetypes) then
        return configuration(language, name, { program = require("dap").ABORT })
      end
      return configuration(language, name, language.debug.unit(target))
    end,
  })
end

---@param language user.langs.Language
---@param name string
---@param settings table
function M.start(language, name, settings)
  require("dap").run(configuration(language, name, settings))
end

---Debug only the test at the cursor.
---@param language user.langs.Language
---@param target user.langs.Target
function M.test(language, target)
  if files.save(language.filetypes) then
    M.start(language, "Test at cursor", language.debug.test(target))
  end
end

---Make a debugger save first on every start, because it reads from disk. Reruns
---and a project's `launch.json` don't use the functions above.
---@param language user.langs.Language
---@param adapter dap.AdapterFactory
---@return dap.AdapterFactory
function M.save_first(language, adapter)
  return function(...)
    if files.save(language.filetypes) then
      adapter(...)
    end
  end
end

return M
