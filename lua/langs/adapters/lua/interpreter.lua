---Finds the interpreter that runs a project's Lua code.
---
---Running, testing and debugging all use it, so they see the same packages. It
---is the project's own `./lua`, which `luarocks init` creates, or else the one
---on `$PATH`. Code that uses `vim`, such as a plugin, runs in Neovim instead,
---without this config.
---
---Tests need busted in the project, and coverage needs LuaCov too. Install them
---with `./luarocks install`, and `./lua` finds them. Neovim needs their Lua 5.1
---versions, and `$LUA_PATH` and `$LUA_CPATH` as `luarocks path` prints them.
---
---The debugger, local-lua-debugger-vscode, needs Node.js and doesn't load in
---Lua 5.5. Programs that bring their own Lua, such as LÖVE games, aren't
---supported. Tests for Neovim's own framework, such as this config's, run with
---`make test`, but can't be covered or debugged.
---@see https://lunarmodules.github.io/busted/
---@see https://github.com/lunarmodules/luacov
---@see https://github.com/tomblind/local-lua-debugger-vscode

local M = {}

---Not nlua, the usual way to run busted in Neovim: it reads its input after the
---script ends, so a debugged test would never finish.
local NEOVIM = { "nvim", "-l" }

---Where code reads a field of `vim`. A text search would also find it in
---strings and comments, and in fields of other tables with that name.
local NEOVIM_USES = vim.treesitter.query.parse(
  "lua",
  [[
    (dot_index_expression table: (identifier) @name (#eq? @name "vim"))
    (bracket_index_expression table: (identifier) @name (#eq? @name "vim"))
  ]]
)

---@param path string
---@return boolean
local function uses_neovim(path)
  local file = io.open(path)
  if not file then
    return false
  end
  local text = file:read("*a")
  file:close()
  -- Most files of other projects never mention it, so don't parse those.
  if not text:find("vim", 1, true) then
    return false
  end
  local tree = assert(vim.treesitter.get_string_parser(text, "lua"):parse())[1]
  return NEOVIM_USES:iter_captures(tree:root(), text)() ~= nil
end

---Whether any module in the project's `lua` folder uses Neovim. A spec may not
---use it itself, but still load modules that do.
---@param path string
---@return boolean
local function is_neovim_project(path)
  local root = vim.fs.root(path, function(name, dir)
    return name == "lua" and vim.fn.isdirectory(vim.fs.joinpath(dir, name)) == 1
  end)
  if not root then
    return false
  end
  local folder = vim.fs.joinpath(root, "lua")
  return vim.iter(vim.fs.dir(folder, { depth = math.huge })):any(function(name, type)
    return type == "file" and vim.endswith(name, ".lua") and uses_neovim(vim.fs.joinpath(folder, name))
  end)
end

---Command that runs a Lua script, to put before the script's path.
---@param path string file that will run
---@return string[]
function M.find(path)
  if uses_neovim(path) or is_neovim_project(path) then
    return vim.list_slice(NEOVIM)
  end
  local root = vim.fs.root(path, function(name, dir)
    -- A folder of modules often has this name too.
    return name == "lua" and vim.fn.executable(vim.fs.joinpath(dir, name)) == 1
  end)
  return { root and vim.fs.joinpath(root, "lua") or "lua" }
end

---Command that runs a file from its project's folder. The file must be saved
---first, because the interpreter depends on the code on disk.
---@param file user.lua.File
---@param launcher? string script that runs the file, instead of the interpreter
---@return string[]
function M.run(file, launcher)
  local args = M.find(file.path)
  table.insert(args, launcher)
  table.insert(args, file.arg)
  return args
end

return M
