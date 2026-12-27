---@meta
---The shared definitions: what a language can define, what the engine gives it
---and what the engine keeps to itself.
---
---Add a field to `user.langs.Language` only when the engine has to use it. What
---only one language can do goes in its own `keys`.

-- What a language defines, in `lua/langs/languages/`.

---@class user.langs.Language
---@field name string
---@field filetypes string[] files to save before running anything
---@field scopes table<user.langs.Scope, string> what the language calls each scope it has
---@field build? fun(target: user.langs.Target): user.langs.Command
---@field run? fun(target: user.langs.Target): user.langs.Command
---@field debug? user.langs.Debug
---@field test_tools? user.langs.TestTool[] the first one that fits the project is used, so the last one should fit every project
---@field servers? user.langs.Server[] the first one that fits the project is used
---@field find_program? fun(name: string, path: string): string the project's own version of the program that starts a server's `command`
---@field keys? user.langs.OwnKey[]
---@field parser? string treesitter parser that finds what is at the cursor
---@field target fun(context: user.langs.Context): user.langs.Target?, string? or nothing and the reason
---@field parse_line fun(line: string, cwd: string): user.langs.Place?
---@field explain? fun(lines: string[]): string? reason for a failure that the output doesn't make clear

---What a command acts on: what is under the cursor, the smallest part that runs
---on its own (a Go package, a Python file), or everything.
---@alias user.langs.Scope "cursor"|"unit"|"project"

---Development server. It fits a project when one of `files` is in the current
---file's folder or above it, and runs in the folder that `files` starts from.
---@class user.langs.Server
---@field name string
---@field files string[] looked for in this order
---@field contains? string text that the file must have
---@field command string[]

---Runs tests.
---@class user.langs.TestTool
---@field name string the command, as shown in messages
---@field root fun(path: string): string? the project's folder, or nothing when the project doesn't use this tool
---@field test fun(target: user.langs.Target, extra: string[]): user.langs.Command
---@field coverage? user.langs.Coverage

---@class user.langs.Coverage
---@field args fun(folder: string): string[] added to the arguments of `test`, to write a report in this folder
---@field env? fun(folder: string): table<string, string>
---@field read fun(target: user.langs.Target, folder: string): user.langs.CoveredLines? nothing when the tests didn't measure any

---Settings for nvim-dap, without the `type`, `request` and `name`.
---@class user.langs.Debug
---@field type string name of the debug adapter in nvim-dap
---@field unit fun(target: user.langs.Target): table
---@field test fun(target: user.langs.Target): table?, string? or nothing and the reason

---Key that every language gets, if it has the `needs` and `scope`.
---@class user.langs.Key
---@field [1] string
---@field [2] string name of a function in `lua/langs/engine/actions.lua`
---@field needs? "build"|"run"|"debug"|"servers"|"test_tools"|"coverage" field of the language, or `coverage` in any of its test tools
---@field scope? user.langs.Scope
---@field desc string

---Key that only one language has.
---@class user.langs.OwnKey
---@field [1] string
---@field [2] fun(target: user.langs.Target): user.langs.Command?, string? or nothing and the reason
---@field scope user.langs.Scope
---@field desc string

-- What the engine and a language's adapter pass to each other.

---Where a key was pressed.
---@class user.langs.Context
---@field scope user.langs.Scope
---@field buf integer
---@field path string full path of the file
---@field node? TSNode what is at the cursor, for that scope in a language with a `parser`
---@field test_tool? user.langs.TestTool the one that fits the project
---@field root? string the project's folder, as that tool finds it

---@class user.langs.Target
---@field path string the current file
---@field cwd string where to run commands
---@field test_tool? user.langs.TestTool set by the engine, from the context

---@class user.langs.Command
---@field args string[]
---@field cwd string
---@field env? table<string, string> added to Neovim's environment
---@field title? string for when the arguments are hard to read
---@field program? string what must be installed, if not the first argument

---Place that a line of output names. It has no text when the line has no
---message of its own, as in a traceback.
---@class user.langs.Place
---@field filename string
---@field lnum integer
---@field col? integer
---@field text? string

---Whether each measured line ran, by path and line number.
---@alias user.langs.CoveredLines table<string, table<integer, boolean>>

-- What only the engine uses.

---What `lua/langs/engine/runner.lua` keeps about a language's commands.
---@class user.langs.Session
---@field state "idle"|"running"|"stopping"
---@field job? integer
---@field buf? integer output of the last command
---@field current? user.langs.Run
---@field next? user.langs.Run starts when the current one has stopped
---@field last? user.langs.Run what to rerun
---@field list_id? integer quickfix list with the last failures
---@field arguments? string last given to a program, to offer again at the prompt

---@class user.langs.Run
---@field language user.langs.Language
---@field command user.langs.Command
---@field on_start? fun() called right before it starts, when the previous command has stopped
---@field on_end? fun(result: user.langs.Result)

---@class user.langs.Result
---@field status "passed"|"failed"|"replaced"|"not started"
---@field reason? string why it didn't start
---@field lines? string[] output of a command that passed or failed
---@field started? { sec: integer, nsec: integer } when that command started
