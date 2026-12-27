---Treesitter parsers to install, no plugin dependencies.
---
---Plain data, read by `lua/plugins/treesitter/nvim-treesitter.lua`, which
---installs missing ones in the background at startup, and by
---`.github/scripts/install.lua`. `init.lua` doesn't load this module.
---
---This list makes a parser part of the config on every machine; `:TSInstall`
---alone installs on the current machine only.
---
---Entries are language names, not filetypes (`tsx` for typescriptreact,
---`bash` for sh). To find the name for the current buffer:
---  `:lua =vim.treesitter.language.get_lang(vim.bo.filetype)`
---Neovim already bundles c, lua, markdown, query, vim and vimdoc.

---@type string[]
return {
  -- Shell and config formats
  "bash",
  "json",
  "toml",
  "yaml",

  -- Git: `git diff` output and the buffers git opens in the editor
  "diff",
  "git_rebase", -- `git rebase -i` todo list
  "gitcommit",

  -- Programming languages
  "go",
  "gomod", -- `go.mod`
  "gosum", -- `go.sum`
  "gowork", -- `go.work`
  "python",

  -- Web
  "css",
  "html",
  "javascript",
  "tsx",
  "typescript",

  -- Injections: never a buffer's own language; they highlight code embedded
  -- in another one
  "jsdoc", -- `/** @param */` comments in JavaScript and TypeScript
  "luadoc", -- `---@type` annotations in Lua
  "luap", -- Lua patterns in `string.match`, `gsub`, ...
  "regex", -- regex literals in JavaScript, Python, ...
}
