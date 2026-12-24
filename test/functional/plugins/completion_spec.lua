---Keys of the completion menu.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

---@param want boolean
local function expect_menu(want)
  t.retry(nil, 5000, function()
    t.eq(want, n.exec_lua("return require('blink.cmp').is_menu_visible()"))
  end)
end

---Wait until the menu's keys exist, and list them. Entering insert mode loads
---the plugin, which misses text typed at once.
---@return string[]
local function menu_keys()
  local keys
  t.retry(nil, 5000, function()
    keys = {}
    for _, map in ipairs(n.api.nvim_buf_get_keymap(0, "i")) do
      if vim.startswith(map.desc or "", "blink.cmp") then
        table.insert(keys, map.lhs)
      end
    end
    assert(#keys > 0, "no keys")
  end)
  table.sort(keys)
  return keys
end

---Type the start of two words of the buffer, and wait for the menu.
local function open_menu()
  config.open_project({ { "a.txt", "wordone wordtwo\n" } })
  n.feed("Go")
  menu_keys()
  n.feed("wor")
  expect_menu(true)
end

t.describe("completion", function()
  t.before_each(config.start)

  t.it("opens, moves and accepts", function()
    open_menu()
    n.feed("<C-n><C-p><C-y>")
    t.retry(nil, 5000, function()
      local line = n.fn.getline(".")
      assert(line == "wordone" or line == "wordtwo", line)
    end)
  end)

  -- Starts from a new menu, because blink.cmp ignores the change that follows
  -- an accepted word. Each key waits for the menu: text that blink.cmp notices
  -- only after closing would open it again.
  t.it("closes and opens again", function()
    open_menu()
    n.feed("<C-e>")
    expect_menu(false)
    n.feed("<C-Space>")
    expect_menu(true)
    n.feed("<C-e>")
    expect_menu(false)
  end)

  t.it("maps only these keys", function()
    config.open_project({ { "a.txt", "" } })
    n.feed("i")
    t.eq({
      "<C-B>",
      "<C-E>",
      "<C-F>",
      "<C-N>",
      "<C-P>",
      "<C-Space>",
      "<C-Y>",
      "<Down>",
      "<S-Tab>",
      "<Tab>",
      "<Up>",
    }, menu_keys())
  end)

  t.it("leaves the command line to Neovim", function()
    config.open_project({ { "a.txt", "" } })
    local before = n.api.nvim_get_keymap("c")
    n.feed("i")
    menu_keys()
    n.feed("<Esc>:")
    t.eq({}, n.api.nvim_buf_get_keymap(0, "c"))
    t.eq(before, n.api.nvim_get_keymap("c"))
  end)
end)
