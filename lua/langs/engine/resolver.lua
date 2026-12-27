---Finds what a key acts on, and which of a language's test tools and servers
---fit the project.

local context = require("langs.engine.context")

local M = {}

---@param language user.langs.Language
---@param path string
---@return user.langs.TestTool?
---@return string? root the project's folder
local function find_test_tool(language, path)
  for _, tool in ipairs(language.test_tools or {}) do
    local root = tool.root(path)
    if root then
      return tool, root
    end
  end
end

---Find what a command acts on. Warns when there is nothing.
---@param language user.langs.Language
---@param scope user.langs.Scope
---@return user.langs.Target?
function M.find_target(language, scope)
  local target
  local here, reason = context.read(language, scope)
  if here then
    here.test_tool, here.root = find_test_tool(language, here.path)
    target, reason = language.target(here)
  end
  if here and target then
    target.test_tool = here.test_tool
  elseif reason then
    vim.notify(reason, vim.log.levels.WARN)
  end
  return target
end

---@param path string
---@param text? string
---@return boolean
local function is_file_with(path, text)
  if vim.fn.filereadable(path) == 0 then
    return false
  end
  return not text or vim.iter(io.lines(path)):any(function(line)
    return line:find(text, 1, true) ~= nil
  end)
end

---The folder to run a server in, if it fits a file's project.
---@param server user.langs.Server
---@param path string
---@return string?
local function find_server_root(server, path)
  for _, name in ipairs(server.files) do
    for folder in vim.fs.parents(path) do
      if is_file_with(vim.fs.joinpath(folder, name), server.contains) then
        return folder
      end
    end
  end
end

---@param language user.langs.Language
---@param path string
---@return user.langs.Server?
---@return string? root the folder to run it in
function M.find_server(language, path)
  for _, server in ipairs(language.servers) do
    local root = find_server_root(server, path)
    if root then
      return server, root
    end
  end
end

return M
