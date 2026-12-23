---Go buffers: keys to build, run, test and debug.
---
---`:nmap <localleader>` lists them. `lua/lang/go/init.lua` explains where the
---commands run.
---
---In `after/`, because Neovim's own Go file runs later than `ftplugin/` here
---and would overwrite `b:undo_ftplugin`.

local go = require("lang.go")

---@param lhs string
---@param rhs function
---@param desc string
local function map(lhs, rhs, desc)
  lhs = "<localleader>" .. lhs
  vim.keymap.set("n", lhs, rhs, { buffer = true, desc = desc })
  -- `exe` because `:nunmap` would take a `|` added after it as part of the key.
  vim.b.undo_ftplugin = (vim.b.undo_ftplugin or "") .. ("\n silent! exe 'nunmap <buffer> %s'"):format(lhs)
end

map("b", go.build_package, "Build Go package")
map("B", go.build_module, "Build Go module")
map("r", go.run, "Run Go package")
map("R", go.run_with_args, "Run Go package with arguments")
map("t", go.test_at_cursor, "Test Go function under cursor")
map("d", go.debug_test_at_cursor, "Debug Go test under cursor")
map("p", go.test_package, "Test Go package")
map("m", go.test_module, "Test Go module")
map("ct", go.cover_test_at_cursor, "Cover Go function under cursor")
map("cp", go.cover_package, "Cover Go package")
map("cm", go.cover_module, "Cover Go module")
map("cc", go.clear_coverage, "Clear Go coverage")
map("l", go.rerun, "Rerun last Go command")
map("o", go.toggle_output, "Toggle Go output")
