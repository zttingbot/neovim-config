---Django's own test runner, `manage.py test`. Projects that set up
---pytest-django use pytest instead.
---@see https://docs.djangoproject.com/en/stable/topics/testing/overview/

local pytest = require("langs.adapters.python.test.pytest")

---@type user.python.TestTool
local M = { name = "manage.py test" }

---Whether a file is Django's `manage.py`. Other tools use this name too.
---@param name string
---@param dir string
---@return boolean
local function is_manage_py(name, dir)
  local path = vim.fs.joinpath(dir, name)
  return name == "manage.py"
    and vim.fn.filereadable(path) == 1
    and vim.iter(io.lines(path)):any(function(line)
      return line:find("django", 1, true) ~= nil
    end)
end

---Folder of the project's `manage.py`. Nothing without one, or when the project
---uses pytest-django, so pytest is used.
---@param path string
---@return string?
function M.root(path)
  local root = vim.fs.root(path, is_manage_py)
  -- pytest-django needs to know the project's Django settings.
  if root and not pytest.is_configured_with(path, { "DJANGO_SETTINGS_MODULE", "pytest-django" }) then
    return root
  end
end

---Django takes the names Python imports, such as
---`shop.tests.CartTest.test_add`.
---@param path string from the project's folder
---@param names string[] classes and function, outermost first; empty for the file
---@return string
function M.test_name(path, names)
  local module = path:gsub("%.py$", ""):gsub("/__init__$", ""):gsub("/", ".")
  return table.concat(vim.list_extend({ module }, names), ".")
end

---Test what `file.test` names, or the project when it isn't set. Takes no more
---arguments, because only coverage would add them, which isn't supported here.
---@param file user.python.File
---@return user.langs.Command
function M.test(file)
  return {
    args = { file.python, "manage.py", "test", file.test },
    cwd = file.cwd,
    title = "manage.py test" .. (file.test and " " .. file.test or ""),
  }
end

---What debugpy starts to run the same tests as `test`.
---@param file user.python.File
---@return table
function M.debug(file)
  return { program = vim.fs.joinpath(file.cwd, "manage.py"), args = { "test", file.test } }
end

return M
