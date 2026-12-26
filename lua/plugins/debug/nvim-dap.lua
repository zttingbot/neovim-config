---nvim-dap: run a program step by step, with breakpoints and variables.
---
---Talks to a separate debugger program and knows no language by itself: each
---language has its own spec in this folder, and
---`lua/langs/providers/<language>/debug.lua` decides what to debug.
---`:nmap <leader>d` lists its keys, `:DapShowLog` shows why a session failed to
---start, and `:checkhealth dap` checks the setup.
---@see https://github.com/mfussenegger/nvim-dap
---@see :help dap.txt

---Sidebars already opened, kept so their keys close the same window.
local sidebars = {}

---@param name string function of nvim-dap
---@return function
local function dap(name)
  return function()
    require("dap")[name]()
  end
end

---@param name "scopes"|"frames" what nvim-dap calls the content
---@return function
local function toggle_sidebar(name)
  return function()
    local widgets = require("dap.ui.widgets")
    sidebars[name] = sidebars[name] or widgets.sidebar(widgets[name])
    sidebars[name].toggle()
  end
end

local function set_conditional_breakpoint()
  vim.ui.input({ prompt = "Condition: " }, function(condition)
    if condition and condition ~= "" then
      require("dap").set_breakpoint(condition)
    end
  end)
end

local function toggle_console()
  require("dap.repl").toggle()
end

local function evaluate()
  require("dap.ui.widgets").hover()
end

---Evaluate the selected text. `hover()` reads only a `v` selection by itself;
---with `V` or `<C-v>` it would evaluate the word under the cursor.
local function evaluate_selection()
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  -- Python rejects a selected line that keeps its indent.
  local selection = vim.text.indent(0, table.concat(lines, "\n"))
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  require("dap.ui.widgets").hover(function()
    return selection
  end)
end

---@type LazyKeysSpec[]
local KEYS = {
  { "<leader>db", dap("toggle_breakpoint"), desc = "Toggle breakpoint" },
  { "<leader>dB", set_conditional_breakpoint, desc = "Set conditional breakpoint" },
  { "<leader>dc", dap("continue"), desc = "Start or continue debugging" },
  -- After `<leader>dc`, this debugs whichever file or package is open now. A
  -- module or test started with its own key stays the same.
  { "<leader>dl", dap("run_last"), desc = "Rerun last session" },
  { "<leader>dn", dap("step_over"), desc = "Step over" },
  { "<leader>di", dap("step_into"), desc = "Step into" },
  { "<leader>do", dap("step_out"), desc = "Step out" },
  { "<leader>dt", dap("terminate"), desc = "Stop debugging" },
  -- `<CR>` expands the entry under the cursor.
  { "<leader>dv", toggle_sidebar("scopes"), desc = "Toggle variables" },
  { "<leader>df", toggle_sidebar("frames"), desc = "Toggle call stack" },
  { "<leader>de", evaluate, desc = "Evaluate expression" },
  { "<leader>de", evaluate_selection, mode = "x", desc = "Evaluate selection" },
  { "<leader>dr", toggle_console, desc = "Toggle debug console" },
}

---@type LazySpec
return {
  "mfussenegger/nvim-dap",
  keys = KEYS,
  ---Use the colorscheme's debugger colors. nvim-dap would otherwise draw its
  ---signs in the sign column's color, and it keeps signs that already exist.
  ---Then add the languages other specs pass in `opts`.
  ---@param _ LazyPlugin
  ---@param opts { adapters?: table<string, dap.Adapter|dap.AdapterFactory>, configurations?: table<string, dap.Configuration[]> }
  config = function(_, opts)
    vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DapBreakpoint" })
    vim.fn.sign_define("DapBreakpointCondition", { text = "●", texthl = "DapBreakpointCondition" })
    vim.fn.sign_define("DapBreakpointRejected", { text = "○", texthl = "DapBreakpointRejected" })
    -- The default line color, `debugPC`, has no background in a transparent
    -- colorscheme, which would leave the current line unmarked.
    vim.fn.sign_define("DapStopped", { text = "→", texthl = "DapStopped", linehl = "Visual" })

    local dap = require("dap")
    for name, adapter in pairs(opts.adapters or {}) do
      dap.adapters[name] = adapter
    end
    for filetype, configurations in pairs(opts.configurations or {}) do
      dap.configurations[filetype] = configurations
    end
  end,
}
