---Debug keys that work the same for every language, tried with Python.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")
local lang = require("test.helpers.lang")

local expect_ended = lang.expect_ended
local expect_stopped = lang.expect_stopped

local CODE = [[
def double(x):
    y = x * 2
    return y


for i in range(3):
    value = double(i)
print("done")]]

---@return integer[] lines with a breakpoint
local function breakpoint_lines()
  return n.exec_lua(function()
    local lines = {}
    for _, breakpoint in ipairs(require("dap.breakpoints").get(0)[vim.api.nvim_get_current_buf()] or {}) do
      table.insert(lines, breakpoint.line)
    end
    return lines
  end)
end

---@param count integer
local function expect_windows(count)
  t.retry(nil, 5000, function()
    t.eq(count, #n.api.nvim_tabpage_list_wins(0))
  end)
end

t.describe("debug", function()
  t.before_each(config.start)
  t.before_each(function()
    n.command("Lazy load nvim-dap-python")
    t.skip(n.fn.executable("debugpy-adapter") == 0, "no debugpy")
    config.open_project({ { "main.py", CODE } })
  end)

  t.it("toggles breakpoints", function()
    n.feed("2G<Space>db3G<Space>db")
    t.eq({ 2, 3 }, breakpoint_lines())
    n.feed("<Space>db")
    t.eq({ 2 }, breakpoint_lines())
  end)

  t.it("steps, continues, reruns and stops", function()
    n.feed("7G<Space>db<Space>dc")
    expect_stopped("main.py:7")
    n.feed("<Space>di")
    expect_stopped("main.py:2")
    n.feed("<Space>dn")
    expect_stopped("main.py:3")
    n.feed("<Space>do")
    t.retry(nil, 10000, function()
      assert(n.exec_lua("return require('dap').session().current_frame.name") == "<module>", "still inside")
    end)
    n.feed("<Space>dt")
    expect_ended()

    n.feed("<Space>dl")
    expect_stopped("main.py:7")
    n.feed("<Space>dt")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("stops only when a condition is true", function()
    n.feed("2G<Space>dBx == 2<CR>")
    t.eq("DapBreakpointCondition", n.fn.sign_getdefined("DapBreakpointCondition")[1].texthl)
    n.feed("<Space>dc")
    expect_stopped("main.py:2")
    n.feed("<Space>dc")
    expect_ended()
    config.expect_no_errors()
  end)

  t.it("shows variables, the call stack, the console and values", function()
    n.feed("2G<Space>db<Space>dc")
    expect_stopped("main.py:2")
    local before = #n.api.nvim_tabpage_list_wins(0)
    for _, key in ipairs({ "<Space>dv", "<Space>df", "<Space>dr" }) do
      n.feed(key)
      expect_windows(before + 1)
      n.feed(key)
      expect_windows(before)
    end

    -- The word under the cursor, then a selection: `x * 2`.
    for _, keys in ipairs({ "2G0fx<Space>de", "2G0fxv$<Space>de" }) do
      n.feed(keys)
      t.retry(nil, 5000, function()
        t.eq("dap-float", n.eval("&filetype"))
        t.eq("0", config.buffer())
      end)
      n.command("close")
    end
    n.feed("<Space>dt")
    expect_ended()
  end)
end)
