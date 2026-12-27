---Runs in the project's Lua, not in this Neovim.
---
---Runs a script in the debugger, with the arguments that follow its path.
---
---The debugger's own way to start one needs `lua -e`, which Neovim doesn't
---have. The debugger also changes how the script behaves, which this undoes.

local unpack = table.unpack or unpack

---@param message string
local function fail(message)
  io.stderr:write(message, "\n")
  os.exit(1)
end

local script = table.remove(arg, 1)
arg[0] = script

local error, assert, traceback = error, assert, debug.traceback
local resume = coroutine.resume

local loaded, debugger = pcall(dofile, os.getenv("LOCAL_LUA_DEBUGGER_FILEPATH"))
if not loaded then
  -- Lua 5.5 rejects its code.
  fail(("The debugger doesn't load in %s: %s"):format(_VERSION, debugger))
end

-- The debugger reads its commands from standard input, so a script that read it
-- would take them and hang.
io.stdin = assert(io.open("/dev/null"))
io.input(io.stdin)

local chunk, syntax_error = loadfile(script)
if not chunk then
  fail(syntax_error)
end

---@param ok boolean
local function results(ok, ...)
  if not ok then
    error((...), 0)
  end
  return ...
end

---Put back Lua's own error functions. The debugger's stop at errors that the
---script catches, and turn error values into strings, which busted reports as
---another kind of failure.
local function restore_errors()
  _G.error, _G.assert, debug.traceback = error, assert, traceback
  -- Not Lua's own, because breakpoints need the debugger's `create()`.
  coroutine.wrap = function(f)
    local thread = coroutine.create(f)
    return function(...)
      return results(resume(thread, ...))
    end
  end
end

-- Stops at errors that nothing catches, and shows their message. `true` stops
-- before the script too, unseen, because only then can breakpoints be set.
local ok = pcall(debugger.call, function(...)
  restore_errors()
  return chunk(...)
end, true, unpack(arg))
if not ok then
  os.exit(1)
end
