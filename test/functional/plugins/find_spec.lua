---Pickers that search files, text and Neovim itself.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

t.describe("find", function()
  t.before_each(config.start)
  t.before_each(function()
    config.need_command("fzf", "--version")
    local dir = config.open_project({ { "a.txt", "word" }, { "b.txt", "b" } })
    n.command("cd " .. dir)
  end)

  ---Wait until a picker is open.
  ---@return string title
  local function picker_title()
    local title
    t.retry(nil, 10000, function()
      title = n.exec_lua(function()
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "fzf" then
            local chunks = vim.api.nvim_win_get_config(win).title
            return type(chunks) == "table"
                and vim
                  .iter(chunks)
                  :map(function(chunk)
                    return chunk[1]
                  end)
                  :join("")
              or "(no title)"
          end
        end
      end)
      assert(title and title ~= vim.NIL, "no picker")
    end)
    return vim.trim(title)
  end

  for _, case in ipairs({
    { "<Space>ff", "Files" },
    { "<Space>fg", "Grep" },
    { "<Space>fw", "Grep" },
    { "viw<Space>fw", "Grep" },
    { "<Space>fb", "Buffers" },
    { "<Space>fr", "Oldfiles" },
    { "<Space>fh", "Neovim Help" },
    { "<Space>fk", "Keymaps" },
    { "<Space>/", "Buffer Grep" },
  }) do
    t.it("opens a picker with " .. case[1], function()
      n.feed(case[1])
      local title = picker_title()
      -- Followed by the picker's own flags.
      assert(vim.startswith(title, case[2]), title)
      config.expect_no_errors()
    end)
  end
end)
