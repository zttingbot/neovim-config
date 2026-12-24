---Keys that add, change and delete the pair around text.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("surround", function()
  t.before_each(config.start)

  for _, case in ipairs({
    { "word", "ysiw)", "(word)" },
    { "a word", "yss)", "(a word)" },
    { "a word", "ySS)", "(\na word\n)" },
    { "word", "ySiw)", "(\nword\n)" },
    { "(word)", 'lcs)"', '"word"' },
    { "(word)", "lcS)]", "[\nword\n]" },
    { '"word"', 'lds"', "word" },
    { "word", "viwS)", "(word)" },
    { "word", "viwgS)", "(\nword\n)" },
    { "", "i<C-g>s)x<Esc>", "(x)" },
    { "", "i<C-g>S)x<Esc>", "(\n  x\n)" },
    -- Repeats.
    { "a b", "ysiw)W.", "(a) (b)" },
  }) do
    t.it(("turns %q into %q with %s"):format(case[1], case[3], case[2]), function()
      n.api.nvim_buf_set_lines(0, 0, -1, false, { case[1] })
      n.feed(case[2])
      t.eq(case[3], config.buffer())
    end)
  end
end)
