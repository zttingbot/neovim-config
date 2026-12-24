---The file explorer that `-` opens.

local t = require("test.testutil")
local n = require("test.functional.testnvim")()
local config = require("test.helpers")

---@param want string[]
local function expect_entries(want)
  t.retry(nil, 5000, function()
    -- Each line starts with a hidden id and an icon.
    local names = vim.tbl_map(function(line)
      return line:match("%S+$")
    end, n.api.nvim_buf_get_lines(0, 0, -1, false))
    t.eq(want, names)
  end)
end

---@return integer
local function window_count()
  return #n.api.nvim_tabpage_list_wins(0)
end

t.describe("explorer", function()
  t.before_each(config.start)

  t.it("opens in a split, and a file replaces it", function()
    local dir = config.open_project({ { "a.txt", "a" }, { "b.txt", "b" }, { "sub/c.txt", "c" } })
    n.feed("-")
    expect_entries({ "sub/", "a.txt", "b.txt" })
    t.eq(2, window_count())

    -- A folder opens inside the split, and the same key goes back up.
    n.feed("gg<CR>")
    expect_entries({ "c.txt" })
    t.eq(2, window_count())
    n.feed("-")
    expect_entries({ "sub/", "a.txt", "b.txt" })

    n.feed("G<CR>")
    t.retry(nil, 5000, function()
      t.eq(dir .. "/b.txt", n.api.nvim_buf_get_name(0))
    end)
    t.eq(1, window_count())
    config.expect_no_errors()
  end)

  t.it("closes with its split, or brings back the previous buffer", function()
    local dir = config.open_project({ { "a.txt", "a" } })
    n.feed("-")
    expect_entries({ "a.txt" })
    n.feed("q")
    t.eq(1, window_count())

    n.command("edit " .. dir)
    expect_entries({ "a.txt" })
    n.feed("q")
    t.eq(dir .. "/a.txt", n.api.nvim_buf_get_name(0))
    t.eq(1, window_count())
  end)

  t.it("toggles hidden files, and opens a file in a horizontal split", function()
    config.open_project({ { "a.txt", "a" }, { ".hidden", "h" } })
    n.feed("-")
    expect_entries({ "a.txt" })
    n.feed("g.")
    expect_entries({ "../", ".hidden", "a.txt" })
    n.feed("G<C-x>")
    t.retry(nil, 5000, function()
      t.eq(3, window_count())
    end)
  end)

  t.it("maps only these keys", function()
    config.open_project({ { "a.txt", "a" } })
    n.feed("-")
    expect_entries({ "a.txt" })
    local keys = vim.tbl_map(function(map)
      return map.lhs
    end, n.api.nvim_buf_get_keymap(0, "n"))
    table.sort(keys)
    t.eq({
      "-",
      "<C-C>",
      "<C-P>",
      "<C-R>",
      "<C-S>",
      "<C-T>",
      "<C-X>",
      "<CR>",
      "_",
      "`",
      "g.",
      "g?",
      "g\\",
      "gs",
      "gx",
      "g~",
      "q",
    }, keys)
  end)
end)
