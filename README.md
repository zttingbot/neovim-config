# Neovim config

A personal Neovim configuration built on [lazy.nvim](https://github.com/folke/lazy.nvim) and Neovim's built-in LSP client, with one file per plugin.

## Requirements

### General

- Neovim 0.12 or later
- git
- [fzf](https://github.com/junegunn/fzf)
- The [tree-sitter CLI](https://github.com/tree-sitter/tree-sitter/tree/master/crates/cli) and a C compiler, to build parsers
- curl or wget, unzip, tar and gzip, to install tools
- A [Nerd Font](https://www.nerdfonts.com) set as the terminal font
- A clipboard provider: wl-clipboard on Wayland, xclip or xsel on X11

Optional, for faster searches: [ripgrep](https://github.com/BurntSushi/ripgrep) and [fd](https://github.com/sharkdp/fd).

### Languages

[mise](https://mise.jdx.dev), [activated in your shell](https://mise.jdx.dev/getting-started.html), to install Go, Lua, Node.js and Python:

```sh
mise use --global go lua@5.4 node python
```

Lua is 5.4 because the debugger doesn't support 5.5 yet. Language servers, formatters, linters and debuggers then install by themselves.

## Install

1. Back up your current config, if you have one:

   ```sh
   mv ~/.config/nvim ~/.config/nvim.bak
   mv ~/.local/share/nvim ~/.local/share/nvim.bak
   ```

2. Clone this repository:

   ```sh
   git clone https://github.com/zttingbot/neovim-config.git ~/.config/nvim
   ```

3. Start Neovim:

   ```sh
   nvim
   ```

   The first start installs lazy.nvim and every plugin. Language servers, formatters, linters, debuggers and treesitter parsers then install in the background.

4. When the installs finish, restart Neovim and run `:checkhealth` to find anything missing. `:checkhealth mason` shows tool-install problems.

## Keys

`<leader>` is Space and `<localleader>` is `\`. Press `<leader>fk` to search every keymap.

## Update

- `:Lazy update` updates plugins and writes the new commits to `lazy-lock.json`. Commit that file to pin the same versions on every machine.
- `:MasonToolsUpdate` updates language servers, formatters, linters and debuggers.

## Language support

In Go, Lua and Python, the same `<localleader>` keys build, run, serve, test and debug the current file, where the language supports it. You learn one set of keys, and each project still uses its own tools.

A shared engine saves the files, runs the command, shows its output and lists the errors. Each language only says what to run, so adding one doesn't change the engine. [`lua/langs/README.md`](lua/langs/README.md) explains the design and how to add a language.

## Test

`make test` runs every test, and `make test TEST_FILE=test/functional/langs/<language>` only those for one language. The first run downloads Neovim's test framework and any packages the language tests need. Tests whose tools aren't installed are skipped. The Lua tests also need [LuaRocks](https://luarocks.org), which mise installs with Lua.
