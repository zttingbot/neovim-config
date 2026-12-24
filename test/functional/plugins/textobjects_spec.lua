---Selecting, moving between and swapping functions, classes and parameters.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

local CODE = [[
class A:
    def one(self, b):
        return b

    def two(self):
        return 2]]

t.describe("textobjects", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_parsers("python")
    n.command("enew | setfiletype python")
    n.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(CODE, "\n"))
  end)

  for _, case in ipairs({
    { "af", "def one(self, b):\n        return b" },
    { "if", "return b" },
    { "ac", CODE },
    { "ic", (CODE:gsub("^class A:\n    ", "")) },
  }) do
    t.it("selects " .. case[1], function()
      n.feed("3G$y" .. case[1])
      t.eq(case[2], (n.fn.getreg('"'):gsub("\n$", "")))
    end)
  end

  t.it("selects a parameter, and swaps it", function()
    n.feed("2G0fbyia")
    t.eq("b", n.fn.getreg('"'))
    n.feed("2G0fs<Space>a")
    t.eq("    def one(b, self):", n.fn.getline(2))
    n.feed("<Space>A")
    t.eq("    def one(self, b):", n.fn.getline(2))
    n.feed("2G0fbdaa")
    t.eq("    def one(self):", n.fn.getline(2))
  end)

  t.it("moves between functions", function()
    local at = {}
    n.feed("gg")
    for _, key in ipairs({ "]f", "]f", "[f", "]F", "]F", "[F" }) do
      n.feed(key)
      table.insert(at, n.fn.line("."))
    end
    t.eq({ 2, 5, 2, 3, 6, 3 }, at)
  end)
end)
