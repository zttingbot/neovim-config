---What a Go command acts on: the package, module or test at the cursor.

local M = {}

---Filetypes to save before Go or Delve reads them from disk.
M.filetypes = { "go", "gomod", "gowork" }

---Every package in the module, as an argument to Go.
M.ALL_PACKAGES = "./..."

---@class user.go.Package: user.langs.Target
---@field dir string
---@field arg string the package as an argument to Go
---@field cwd string where to run Go: the module's folder, if there is one
---@field in_module boolean
---@field test? string[] name of the only test to run, then of the subtests in it

---Package of the current file. Warns when there is none.
---@return user.go.Package?
local function current_package()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" or vim.bo.buftype ~= "" then
    vim.notify("This buffer isn't a file on disk", vim.log.levels.WARN)
    return
  end
  path = vim.fs.normalize(vim.fs.abspath(path))
  local dir = vim.fs.dirname(path)
  local root = vim.fs.root(path, "go.mod")
  if not root then
    -- Outside a module, Go only accepts files.
    return { dir = dir, arg = vim.fs.basename(path), cwd = dir, in_module = false }
  end
  local relative = vim.fs.relpath(root, dir)
  -- Without `./`, Go would look for a standard library package.
  return { dir = dir, arg = relative == "." and "." or "./" .. relative, cwd = root, in_module = true }
end

local ESCAPES = { a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v" }
local HEX_DIGITS = { x = 2, u = 4, U = 8 }

---Value of a Go string literal in double quotes.
---@param literal string
---@return string
local function unquote(literal)
  local value = literal:sub(2, -2):gsub("\\(.)(%x*)", function(char, digits)
    local length = HEX_DIGITS[char]
    if length then
      local code = tonumber(digits:sub(1, length), 16)
      -- `\x` is a byte, the others a character.
      local decoded = (char == "x" or code < 128) and string.char(code) or vim.fn.nr2char(code, true)
      return decoded .. digits:sub(length + 1)
    elseif char:find("%d") then
      return string.char(tonumber(char .. digits:sub(1, 2), 8)) .. digits:sub(3)
    end
    return (ESCAPES[char] or char) .. digits
  end)
  return value
end

---Name of the subtest a call like `t.Run("name", ...)` starts.
---@param call TSNode
---@return string? name nothing when it is only known at run time
---@return boolean is_subtest
local function subtest_name(call)
  local func = call:field("function")[1]
  local args = call:field("arguments")[1]
  -- Only the usual names, because other values have a `Run` method too.
  if not func or not args or not vim.list_contains({ "t.Run", "b.Run" }, vim.treesitter.get_node_text(func, 0)) then
    return nil, false
  end
  local arg = args:named_child(0)
  local text = arg and vim.treesitter.get_node_text(arg, 0) or ""
  if arg and arg:type() == "raw_string_literal" then
    return text:sub(2, -2), true
  elseif arg and arg:type() == "interpreted_string_literal" then
    -- Fails on an escape that isn't valid Go, such as one half typed.
    local ok, name = pcall(unquote, text)
    return ok and name or nil, true
  end
  return nil, true
end

---Names of the test, benchmark, fuzz test or example around the cursor and of
---the subtests in it, outermost first. Stops at a subtest whose name isn't
---written in the call, as in a table of tests. Warns when there is no test.
---@return string[]?
local function current_test()
  local parser = vim.treesitter.get_parser(0, "go", { error = false })
  if not parser then
    vim.notify("Finding the test needs the Go treesitter parser: `:TSInstall go`", vim.log.levels.WARN)
    return
  end
  parser:parse()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  -- The indent before `t.Run` is outside the call.
  local indent = #vim.api.nvim_get_current_line():match("^%s*")
  local node = vim.treesitter.get_node({ pos = { row - 1, math.max(col, indent) } })
  local subtests = {}
  while node and node:type() ~= "function_declaration" do
    if node:type() == "call_expression" then
      local name, is_subtest = subtest_name(node)
      if name and name ~= "" then
        table.insert(subtests, 1, name)
      elseif is_subtest then
        -- Those inside can't be selected without this one.
        subtests = {}
      end
    end
    node = node:parent()
  end
  local name_node = node and node:field("name")[1]
  local name = name_node and vim.treesitter.get_node_text(name_node, 0) or ""
  for _, prefix in ipairs({ "Test", "Benchmark", "Fuzz", "Example" }) do
    -- Go ignores names like `Testify`, with a lowercase letter next.
    if vim.startswith(name, prefix) and not name:find("^%l", #prefix + 1) then
      return vim.list_extend({ name }, subtests)
    end
  end
  vim.notify("The cursor isn't in a test function", vim.log.levels.WARN)
end

---Pattern for `-run` and `-bench` that matches only this test.
---@param names string[] the test and the subtests in it
---@return string
local function test_pattern(names)
  -- Go matches each part between slashes on its own, also when the slash is in
  -- a subtest's name.
  local parts = vim.split(table.concat(names, "/"), "/")
  return table.concat(
    vim.tbl_map(function(part)
      local pattern = part
        :gsub("[%^%$%.%[%]|()*+?{}\\]", "\\%0")
        -- Go puts control characters in the name as escapes. It turns the ones
        -- left out here, which are spaces, into `_` in the pattern too.
        :gsub(
          "[%z\1-\8\14-\31\127]",
          function(char)
            return "\\\\" .. (({ ["\a"] = "a", ["\b"] = "b" })[char] or ("x%02x"):format(char:byte()))
          end
        )
      return "^" .. pattern .. "$"
    end, parts),
    "/"
  )
end

---Flags that select only this test.
---@param names string[] the test and the subtests in it
---@param prefix "-"|"-test." for `go test`, or for the test binary it builds
---@return string[]
function M.test_flags(names, prefix)
  if vim.startswith(names[1], "Benchmark") then
    -- `-bench` alone would run the package's tests too.
    return { prefix .. "run=^$", prefix .. "bench=" .. test_pattern(names) }
  end
  return { prefix .. "run=" .. test_pattern(names) }
end

---Find what a command acts on. Warns when there is nothing.
---@param scope user.langs.Scope
---@return user.go.Package?
function M.find(scope)
  local test = scope == "cursor" and current_test() or nil
  if scope == "cursor" and not test then
    return
  end
  local pkg = current_package()
  if pkg and scope == "project" then
    if not pkg.in_module then
      vim.notify("No `go.mod` in this folder or above it", vim.log.levels.WARN)
      return
    end
    pkg.arg = M.ALL_PACKAGES
  end
  if pkg then
    pkg.test = test
  end
  return pkg
end

return M
