---Finds the Python that runs a project's code.
---
---Running, testing and debugging all use it, so they see the same packages.

local M = {}

---Folders that hold a project's virtual environment.
local VENV_FOLDERS = { ".venv", "venv" }

---Interpreter of a virtual environment directly inside `dir`, if it has one.
---@param dir string
---@return string?
local function venv_python(dir)
  for _, folder in ipairs(VENV_FOLDERS) do
    local python = vim.fs.joinpath(dir, folder, "bin", "python")
    if vim.fn.executable(python) == 1 then
      return python
    end
  end
end

---Interpreter of the active virtual environment, or of the nearest working one
---above the file or directory. An empty `.venv` must not hide a working one
---further up. Buffers without a file search from the current directory.
---@param source? string path to search from instead of the current file
---@return string
function M.find(source)
  local active = vim.env.VIRTUAL_ENV or vim.env.CONDA_PREFIX
  if active then
    return vim.fs.joinpath(active, "bin", "python")
  end
  local root = vim.fs.root(source or 0, function(name, dir)
    return vim.list_contains(VENV_FOLDERS, name) and venv_python(dir) ~= nil
  end)
  return root and venv_python(root) or "python3"
end

return M
