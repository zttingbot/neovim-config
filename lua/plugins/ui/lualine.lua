---lualine.nvim: statusline.
---
---One statusline across the bottom, themed from the active colorscheme.
---Sections are lualine's defaults except where overridden below.
---@see https://github.com/nvim-lualine/lualine.nvim
---@see :help lualine.txt

---@type LazySpec
return {
  "nvim-lualine/lualine.nvim",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  event = "VeryLazy",
  opts = {
    options = {
      globalstatus = true,
      -- Flat look: no glyphs between sections or between items inside a
      -- section, just colored blocks.
      section_separators = "",
      component_separators = "",
    },
    sections = {
      -- lualine's default `lualine_x`, with the attached LSP servers first:
      -- a spinner while a server reports work (e.g. indexing), ✓ when done.
      lualine_x = { "lsp_status", "encoding", "fileformat", "filetype" },
    },
  },
}
