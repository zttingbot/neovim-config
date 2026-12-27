---Go's built-in test framework: the `testing` package, run by `go test`.
---
---Finds the test at the cursor, builds the command that runs it and reads the
---coverage it measures. Packages such as testify need nothing else, because
---`go test` runs their tests too.
---@see https://pkg.go.dev/testing

---@class user.go.Test: user.langs.TestTool
local M = { name = "go test" }

---The module's folder, or the file's own outside a module.
function M.root(path)
  return vim.fs.root(path, "go.mod") or vim.fs.dirname(path)
end

---Every package in the module, as an argument to Go.
M.ALL_PACKAGES = "./..."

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
function M.names_around(node, buf)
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
function M.flags(names, prefix)
  if vim.startswith(names[1], "Benchmark") then
    -- `-bench` alone would run the package's tests too.
    return { prefix .. "run=^$", prefix .. "bench=" .. test_pattern(names) }
  end
  return { prefix .. "run=" .. test_pattern(names) }
end

---@param pkg user.go.Package
---@param extra string[]
---@return user.langs.Command
function M.test(pkg, extra)
  -- Failures otherwise name only the file, not its folder.
  local args = { "go", "test", "-fullpath" }
  if pkg.arg ~= M.ALL_PACKAGES then
    -- Run the tests even when Go has a cached result. A whole module can be
    -- slow, so it uses those.
    table.insert(args, "-count=1")
  end
  vim.list_extend(args, extra)
  if pkg.test then
    table.insert(args, "-v")
    vim.list_extend(args, M.flags(pkg.test, "-"))
  end
  table.insert(args, pkg.arg)
  return { args = args, cwd = pkg.cwd }
end

---@param folder string
---@return string
local function profile_in(folder)
  return vim.fs.joinpath(folder, "profile.out")
end

---Name of the module in a folder, which starts its packages' import paths.
---@param root string
---@return string?
local function module_name(root)
  for line in io.lines(vim.fs.joinpath(root, "go.mod")) do
    local name = line:match('^module%s+"?([^%s"]+)')
    if name then
      return name
    end
  end
end

---Leave out the blank lines and comments that the measured ranges also hold.
---@param result user.langs.CoveredLines
local function drop_lines_without_code(result)
  for path, lines in pairs(result) do
    local source = vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {}
    for lnum, text in ipairs(source) do
      if not text:find("%S") or text:find("^%s*//") then
        lines[lnum] = nil
      end
    end
  end
end

---Read which lines ran from the profile, whose lines look like
---`example.com/app/user/user.go:12.20,14.3 2 0`: a range, its number of
---statements and how often it ran.
---@param pkg user.go.Package
---@param profile string
---@return user.langs.CoveredLines
local function read_profile(pkg, profile)
  local prefix = pkg.in_module and (module_name(pkg.cwd) or "") .. "/"
  local result = {}
  for _, line in ipairs(vim.fn.readfile(profile)) do
    local file, first, last, last_col, runs = line:match("^(.+):(%d+)%.%d+,(%d+)%.(%d+) %d+ (%d+)$")
    if file then
      local path
      if prefix and vim.startswith(file, prefix) then
        path = vim.fs.joinpath(pkg.cwd, file:sub(#prefix + 1))
      else
        -- Outside a module there is no import path, only one folder.
        path = vim.fs.joinpath(pkg.dir, vim.fs.basename(file))
      end
      result[path] = result[path] or {}
      -- The end is exclusive, so column 1 leaves that line out.
      for lnum = tonumber(first), tonumber(last) - (last_col == "1" and 1 or 0) do
        -- `if err != nil {` ran even when its body didn't, and is in both
        -- ranges.
        result[path][lnum] = result[path][lnum] or tonumber(runs) > 0
      end
    end
  end
  drop_lines_without_code(result)
  return result
end

---@type user.langs.Coverage
M.coverage = {
  args = function(folder)
    return { "-coverprofile=" .. profile_in(folder) }
  end,

  ---@param pkg user.go.Package the tested package, or one in the tested module
  read = function(pkg, folder)
    local profile = profile_in(folder)
    -- A run that doesn't compile writes none.
    if vim.fn.filereadable(profile) == 1 then
      return read_profile(pkg, profile)
    end
  end,
}

return M
