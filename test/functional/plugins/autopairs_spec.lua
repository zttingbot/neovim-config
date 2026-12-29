---Keys that insert, delete and move the closing bracket or quote.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("autopairs", function()
  t.before_each(config.start)

  for _, case in ipairs({
    { "", "i(", "()" },
    { "", "i()", "()" },
    { "", "i(<BS>", "" },
    { "ab", "A<BS>", "a" },
    { "", "i{<CR>x", "{\nx\n}" },
    { "", "i(<CR>x", "(\nx\n)" },
    { "  a", "A (<CR>x", "  a (\n  x\n  )" },
    { "ab", "A<CR>x", "ab\nx" },
    { "foobar", "i(<M-e>", "(foobar)" },
  }) do
    t.it(("turns %q into %q with %s"):format(case[1], case[3], case[2]), function()
      n.api.nvim_buf_set_lines(0, 0, -1, false, { case[1] })
      n.feed(case[2])
      -- Fast wrap finishes a moment after its key.
      t.retry(nil, 1000, function()
        t.eq(case[3], config.buffer())
      end)
    end)
  end

  for _, case in ipairs({
    { "  a {}", "  a {\n    x\n  }" },
    { "  a ()", "  a (\n  x\n  )" },
  }) do
    t.it(("opens a block in %q with 'smartindent'"):format(case[1]), function()
      n.command("setlocal autoindent smartindent nocindent indentexpr= shiftwidth=2 expandtab")
      n.api.nvim_buf_set_lines(0, 0, -1, false, { case[1] })
      n.feed("A<Left><CR>x<Esc>")
      t.eq(case[2], config.buffer())
    end)
  end
end)
