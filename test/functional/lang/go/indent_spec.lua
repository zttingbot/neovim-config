---Indenting Go while typing and when reindenting with `=`.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("Go indent", function()
  t.before_each(config.start)

  t.it("keeps gofmt's layout when reindenting Go", function()
    config.need_parsers("go")
    local lines = vim.fn.readfile("test/fixtures/go/indent.go")
    n.command("enew! | setfiletype go")
    n.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    n.command("silent normal! gg=G")
    t.eq(table.concat(lines, "\n"), config.buffer())
  end)

  t.it("indents typed Go", function()
    config.need_parsers("go")
    config.type(
      "go",
      "func main() {<CR>fmt.Println(<CR>1,<Down><End><CR>"
        .. "switch a {<CR>case 1:<CR>x()<CR>default:<CR>y()<Down><End><CR>z()"
    )
    config.expect_buffer([[
func main() {
	fmt.Println(
		1,
	)
	switch a {
	case 1:
		x()
	default:
		y()
	}
	z()
}]])
  end)
end)
