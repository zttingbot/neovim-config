---Helpers for testing language commands and debugging.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()

local M = {}

---Text of the terminal split, or nothing when it is hidden. Joined into one
---line, because the terminal breaks long ones.
---@return string?
function M.output()
  return n.exec_lua(function()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].buftype == "terminal" then
        return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false))
      end
    end
  end)
end

---@param text string
function M.expect_output(text)
  t.retry(nil, 30000, function()
    local got = M.output() or "(hidden)"
    assert(got:find(text, 1, true), ("no %q in: %s"):format(text, got))
  end)
end

---Wait for a message, such as a warning.
---@param text string
function M.expect_message(text)
  t.retry(nil, 30000, function()
    local messages = n.exec_capture("messages")
    assert(messages:find(text, 1, true), ("no %q in: %s"):format(text, messages))
  end)
end

---Wait for the quickfix list to hold these places.
---@param dir string the project
---@param want string[] as `<path in the project>:<line>`
function M.expect_quickfix(dir, want)
  t.retry(nil, 30000, function()
    local got = n.exec_lua(function(root)
      return vim.tbl_map(function(item)
        return ("%s:%d"):format(vim.fs.relpath(root, vim.api.nvim_buf_get_name(item.bufnr)), item.lnum)
      end, vim.fn.getqflist())
    end, dir)
    t.eq(want, got)
  end)
end

---@param covered boolean
---@return integer[] lines marked as covered or uncovered in the current buffer
function M.marked_lines(covered)
  return n.exec_lua(function(group)
    local ns = vim.api.nvim_create_namespace("user_coverage")
    local lines = {}
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
      if mark[4].sign_hl_group == group then
        table.insert(lines, mark[2] + 1)
      end
    end
    return lines
  end, covered and "DiagnosticSignOk" or "DiagnosticSignWarn")
end

---Text of the debug console, or nothing when it is hidden.
---@return string?
function M.console()
  return n.exec_lua(function()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].filetype == "dap-repl" then
        return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
      end
    end
  end)
end

---@param text string
function M.expect_console(text)
  t.retry(nil, 40000, function()
    local got = M.console() or "(hidden)"
    assert(got:find(text, 1, true), ("no %q in: %s"):format(text, got))
  end)
end

---Wait until the program is paused at this place.
---@param want string as `<file name>:<line>`
function M.expect_stopped(want)
  t.retry(nil, 40000, function()
    local got = n.exec_lua(function()
      local session = require("dap").session()
      local frame = session and session.stopped_thread_id and session.current_frame
      return frame and ("%s:%d"):format(vim.fs.basename(frame.source.path), frame.line) or "(not stopped)"
    end)
    t.eq(want, got)
  end)
end

function M.expect_ended()
  t.retry(nil, 40000, function()
    t.eq(true, n.exec_lua("return require('dap').session() == nil"))
  end)
end

---Wait until a server offers to organize the current buffer's imports. Being
---attached isn't enough: gopls still has to load the project.
---@param name string
function M.wait_for_import_server(name)
  t.retry(nil, 15000, function()
    t.eq(
      true,
      n.exec_lua(function(server)
        local client = vim.lsp.get_clients({ bufnr = 0, name = server })[1]
        if not client then
          return false
        end
        local params = vim.lsp.util.make_range_params(0, client.offset_encoding)
        params.context = { only = { "source.organizeImports" }, diagnostics = {} }
        local response = client:request_sync("textDocument/codeAction", params, 5000, 0)
        return response ~= nil and #(response.result or {}) > 0
      end, name)
    )
  end)
end

return M
