# Language support

The same keys build, run, serve, test and debug the current file in every language, with the project's own tools. A language only says what to run; a shared engine does the rest.

## What it does

All keys start with `<localleader>`:

- **Build and run:** `b` builds, `r` runs, `R` runs with arguments and `s` starts the development server.
- **Test:** `t` tests what is under the cursor, `p` the package or file, and `m` the whole module or project.
- **Coverage:** `ct`, `cp` and `cm` run the same tests and mark the lines they ran and missed. `cc` clears the marks.
- **Debug:** `d` debugs the test under the cursor.
- **Last command:** `l` runs it again and `o` shows or hides its output.

A key appears only if the language has what it needs, so Lua has no build key. A language can also add keys of its own, such as Go's `P`, which tests for data races. `:nmap <localleader>` lists the keys of the current file, and [`keymaps.lua`](keymaps.lua) defines the shared ones.

## Why it is built this way

- **One engine:** languages differ in what they run, not in what happens around it. Saving, showing output and listing errors exist once, so they behave the same everywhere and a fix reaches every language.
- **`config/` apart from `adapters/`:** what a language runs changes more often than how it runs, so the choices fit in one short file without the details.
- **Adapters only return values:** they may read files, but never save, ask, warn or start anything. The same file and cursor always give the same command, which makes them easy to test.
- **The engine and the languages don't load each other:** the engine gets the language as a value, so a new language needs no change to the engine or to other languages.

`test/functional/langs/config_spec.lua` checks the last two rules for every language.

## How a key press works

What happens on `<localleader>t` in a Go test:

1. When the file opened, `after/ftplugin/go.lua` passed Go's config to `attach` in `init.lua`, which mapped the keys Go supports.
2. On the key press, `engine/resolver.lua` reads the file and cursor, and picks the first test tool that fits the project.
3. Go's `target` finds the test around the cursor. If there is none, it returns the reason, the engine shows it and nothing runs.
4. `engine/runner.lua` saves the modified Go files, then asks the test tool for its command: `go test` for only that test.
5. The runner stops Go's previous command if it is still running, and runs the new one in a split.
6. If the command fails, Go's `parse_line` finds the file and line in each line of output, and the engine puts them in the quickfix list.

## Words to know

- **Scope:** how much a key acts on: `cursor`, `unit` (the smallest part that runs on its own, such as a Go package or a Python file) or `project`.
- **Target:** what the adapter found for that scope, such as one test, and the folder to run in.
- **Command:** the arguments, folder and environment to run. It is a value; only the engine starts it.
- **Test tool:** a way to run tests, such as pytest or Django's. A language lists several when projects differ.

## Where things are

- `init.lua`: maps the keys a language supports.
- `keymaps.lua`: the shared keys.
- `types.lua`: every field a language can define, and what the engine and adapters pass each other.
- `config/<language>.lua`: what each key runs in that language.
- `adapters/<language>/`: how. It finds the target, builds commands and reads their output.
- `engine/`: everything that is the same in every language.
  - `actions.lua`: what each shared key does.
  - `context.lua`: reads the file and cursor, and saves files.
  - `resolver.lua`: finds the target, and the test tool and server that fit the project.
  - `runner.lua`: runs commands, one at a time per language.
  - `output.lua`: the split that shows the output.
  - `quickfix.lua`: lists the places a failed command names.
  - `coverage.lua`: marks the lines tests ran and missed.
  - `debug.lua`: starts nvim-dap with the language's settings.

## Add a language

Go is the simplest example to copy. Paths below start at the root of the repository.

1. **Tools:** add the parser to `lua/core/parsers.lua`, and the language server, formatter, linter and debugger to `lua/core/tools.lua`. Choose the formatter in `lua/plugins/coding/conform.lua`, and override server settings in `after/lsp/<server>.lua`.
2. **Adapter:** in `lua/langs/adapters/<language>/`, write the functions that find the target, build the commands and read their output.
3. **Config:** in `lua/langs/config/<language>.lua`, put them together as a `user.langs.Language`. Only `name`, `filetypes`, `scopes`, `target` and `parse_line` are required; each other field adds keys or helps the adapter.
4. **Keys:** attach them in `after/ftplugin/<filetype>.lua` with `require("langs").attach(require("langs.config.<language>"))`.
5. **Debugger:** register it with nvim-dap in a new file in `lua/plugins/debug/`.
6. **Tests:** add a sample to `test/functional/langs/config_spec.lua`, and the language's own specs in `test/functional/langs/<language>/`.
7. **Runtime:** add it to the `mise use` command in the [main README](../../README.md#languages) for users, and to `mise.ci.toml` for CI, where a skipped test counts as a failure.
