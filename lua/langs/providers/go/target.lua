---What a Go command acts on: the package, module or test at the cursor.

local M = {}

---Every package in the module, as an argument to Go.
M.ALL_PACKAGES = "./..."

---@class user.go.Package: user.langs.Target
---@field path string the current file
---@field dir string
---@field arg string the package as an argument to Go
---@field cwd string where to run Go: the module's folder, if there is one
---@field in_module boolean
---@field test? string[] name of the only test to run, then of the subtests in it

---Package of a file.
---@param path string
---@return user.go.Package
local function package_of(path)
  local dir = vim.fs.dirname(path)
  local root = vim.fs.root(path, "go.mod")
  if not root then
    -- Outside a module, Go only accepts files.
    return { path = path, dir = dir, arg = vim.fs.basename(path), cwd = dir, in_module = false }
  end
  local relative = vim.fs.relpath(root, dir)
  -- Without `./`, Go would look for a standard library package.
  local arg = relative == "." and "." or "./" .. relative
  return { path = path, dir = dir, arg = arg, cwd = root, in_module = true }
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
---@param buf integer
---@return string? name nothing when it is only known at run time
---@return boolean is_subtest
local function subtest_name(call, buf)
  local func = call:field("function")[1]
  local args = call:field("arguments")[1]
  -- Only the usual names, because other values have a `Run` method too.
  if not func or not args or not vim.list_contains({ "t.Run", "b.Run" }, vim.treesitter.get_node_text(func, buf)) then
    return nil, false
  end
  local arg = args:named_child(0)
  local text = arg and vim.treesitter.get_node_text(arg, buf) or ""
  if arg and arg:type() == "raw_string_literal" then
    return text:sub(2, -2), true
  elseif arg and arg:type() == "interpreted_string_literal" then
    -- Fails on an escape that isn't valid Go, such as one half typed.
    local ok, name = pcall(unquote, text)
    return ok and name or nil, true
  end
  return nil, true
end

---Names of the test, benchmark, fuzz test or example around a node and of the
---subtests in it, outermost first. Stops at a subtest whose name isn't written
---in the call, as in a table of tests.
---@param node TSNode?
---@param buf integer
---@return string[]?
local function test_around(node, buf)
  local subtests = {}
  while node and node:type() ~= "function_declaration" do
    if node:type() == "call_expression" then
      local name, is_subtest = subtest_name(node, buf)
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
  local name = name_node and vim.treesitter.get_node_text(name_node, buf) or ""
  for _, prefix in ipairs({ "Test", "Benchmark", "Fuzz", "Example" }) do
    -- Go ignores names like `Testify`, with a lowercase letter next.
    if vim.startswith(name, prefix) and not name:find("^%l", #prefix + 1) then
      return vim.list_extend({ name }, subtests)
    end
  end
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

---Find what a command acts on.
---@param context user.langs.Context
---@return user.go.Package?
---@return string? reason there is none
function M.find(context)
  local pkg = package_of(context.path)
  if context.scope == "cursor" then
    pkg.test = test_around(context.node, context.buf)
    if not pkg.test then
      return nil, "The cursor isn't in a test function"
    end
  elseif context.scope == "project" then
    if not pkg.in_module then
      return nil, "No `go.mod` in this folder or above it"
    end
    pkg.arg = M.ALL_PACKAGES
  end
  return pkg
end

return M
