-- Runs Kotlin tests with Maven in an Overseer task: kotlin-lsp has no test
-- runner. Maven projects only: Gradle ones get no test keys. Maven compiles the
-- current sources first, and Surefire runs on the project's JDK, also on JDK 11
-- (neotest-java's JUnit console jar needs Java 17). The failures and compile
-- errors go to the quickfix list, shown as test_report.lua does.
local M = {}

---@class kotlin_test.Run
---@field file string the test file
---@field filter string Surefire's -Dtest value
---@field label string task name

---@type kotlin_test.Run?
local last_run
---@type any overseer.Task, which lua-language-server does not know here
local last_task

---@param node TSNode
---@param kind string
---@param buf integer
---@return string? text of the first child of this type, without backticks
local function child_text(node, kind, buf)
  for child in node:iter_children() do
    if child:type() == kind then
      return (vim.treesitter.get_node_text(child, buf):gsub("`", ""))
    end
  end
end

-- JUnit's test annotations, also kotlin.test's @Test. Not @BeforeTest, which
-- is no test.
local test_annotations =
  { Test = true, ParameterizedTest = true, RepeatedTest = true, TestFactory = true, TestTemplate = true }

---@param fn TSNode function_declaration
---@param buf integer
local function is_test(fn, buf)
  for child in fn:iter_children() do
    if child:type() == "modifiers" then
      for mod in child:iter_children() do
        -- @Test, @RepeatedTest(3), @org.junit.jupiter.api.Test
        local name = mod:type() == "annotation"
          and vim.treesitter.get_node_text(mod, buf):match("^@[%w_.]-([%w_]+)%f[^%w_.]")
        if name and test_annotations[name] then
          return true
        end
      end
    end
  end
  return false
end

---@param buf integer
---@return TSNode? root
---@return string prefix package name and a dot, or ""
local function parse(buf)
  local parser = vim.treesitter.get_parser(buf, "kotlin", { error = false })
  if not parser then
    return nil, ""
  end
  local root = parser:parse()[1]:root()
  for child in root:iter_children() do
    if child:type() == "package_header" then
      local name = child_text(child, "identifier", buf)
      return root, name and name:gsub("%s", "") .. "." or ""
    end
  end
  return root, ""
end

---@class kotlin_test.Tests
---@field filters string[] the top-level classes, then each nested class and test function
---@field top integer the number of top-level classes, first in filters
---@field lines table<string, integer> line of each function name

---@param buf integer
---@return kotlin_test.Tests
local function find_tests(buf)
  local root, prefix = parse(buf)
  local tests = { filters = {}, top = 0, lines = {} }
  local nested = {}
  ---@param node TSNode
  ---@param class? string the class that holds node, as in the class files
  local function walk(node, class)
    for child in node:iter_children() do
      local inner = class
      if child:type() == "class_declaration" then
        local name = child_text(child, "type_identifier", buf)
        inner = class and class .. "$" .. name or prefix .. name
        if class then
          table.insert(nested, inner)
        else
          table.insert(tests.filters, inner)
        end
      elseif child:type() == "function_declaration" then
        local name, name_node = nil, nil
        for part in child:iter_children() do
          if part:type() == "simple_identifier" then
            name_node = part
            name = (vim.treesitter.get_node_text(part, buf):gsub("`", ""))
            break
          end
        end
        if name and name_node then
          tests.lines[name] = tests.lines[name] or name_node:start() + 1
          if class and is_test(child, buf) then
            table.insert(nested, class .. "#" .. name)
          end
        end
      end
      walk(child, inner)
    end
  end
  if root then
    walk(root)
  end
  tests.top = #tests.filters
  vim.list_extend(tests.filters, nested)
  return tests
end

---@param buf integer
---@return string? filter all top-level classes of the file
local function file_filter(buf)
  local tests = find_tests(buf)
  return tests.top > 0 and table.concat(tests.filters, ",", 1, tests.top) or nil
end

---@param buf integer
---@return string? filter the test function at the cursor, else its class
local function nearest_filter(buf)
  local root, prefix = parse(buf)
  if not root then
    return nil
  end
  local node = vim.treesitter.get_node({ bufnr = buf })
  local method
  local classes = {}
  while node do
    if node:type() == "function_declaration" and not method and is_test(node, buf) then
      method = child_text(node, "simple_identifier", buf)
      classes = {}
    elseif node:type() == "class_declaration" then
      table.insert(classes, 1, child_text(node, "type_identifier", buf))
    end
    node = node:parent()
  end
  if #classes == 0 then
    return nil
  end
  -- A nested class is Outer$Inner in the class files
  return prefix .. table.concat(classes, "$") .. (method and "#" .. method or "")
end

---@param file string
---@return string[]? cmd
---@return string root the folder of the top pom.xml
local function maven_cmd(file, filter)
  local module = vim.fs.root(file, "pom.xml")
  if not module then
    return nil, ""
  end
  local root = module
  local parent = vim.fs.dirname(root)
  while parent ~= root and vim.uv.fs_stat(parent .. "/pom.xml") do
    root, parent = parent, vim.fs.dirname(parent)
  end
  local mvnw = root .. "/mvnw"
  local cmd = {
    vim.fn.executable(mvnw) == 1 and mvnw or "mvn",
    "--batch-mode",
    "test",
    "-Dtest=" .. filter,
    -- Modules that -am adds have no test that matches the filter
    "-Dsurefire.failIfNoSpecifiedTests=false",
  }
  if module ~= root then
    -- The module and the modules it needs, so that their current sources are used
    vim.list_extend(cmd, { "-pl", module:sub(#root + 2), "-am" })
  end
  return cmd, root
end

---@param test string the test in Surefire's output: "com.x.ATest.name(String)[2]",
--- or "name{String}[2]" before Surefire 3
---@param lines table<string, integer> line of each function name
---@return string? name the function: the longest function name that the test starts with
---@return string text the test without the class
local function test_function(test, lines)
  local best, text
  for name in pairs(lines) do
    local i = 1
    while true do
      local at = test:find(name, i, true)
      if not at then
        break
      end
      local before, after = test:sub(at - 1, at - 1), test:sub(at + #name, at + #name)
      if (at == 1 or before == ".") and (after == "" or after:find("[({%[]")) and (not best or #name > #best) then
        best, text = name, test:sub(at)
      end
      i = at + 1
    end
  end
  return best, text or test:match("([^.]+)$") or test
end

-- Reads Maven's output: the Surefire summaries, the failed tests with their
-- line in the test file, and Kotlin and Java compile errors.
---@param run kotlin_test.Run
local function output_parser(run)
  local file_name = vim.fs.basename(run.file)
  local buf = vim.fn.bufadd(run.file)
  vim.fn.bufload(buf)
  local fn_lines = find_tests(buf).lines
  local state = { summaries = 0, run = 0, failed = 0, skipped = 0, failures = {}, errors = {} }
  local seen = {}
  ---@type vim.quickfix.entry? the failed test whose message and stack trace are read
  local failure
  local message, in_trace, has_line

  ---@param line string
  function state.add(line)
    line = line:gsub("\r$", "")
    -- Kotlin 1: "/x/A.kt: (10, 39) msg", Kotlin 2: "file:///x/A.kt:10:39 msg",
    -- Maven's summary of both, and javac: "/x/A.java:[10,39] msg"
    local path, lnum, col, msg = line:match("^%[ERROR%] (/.-%.kt): %((%d+), (%d+)%) (.*)")
    if not path then
      path, lnum, col, msg = line:match("^%[ERROR%] file://(/.-%.kt):(%d+):(%d+) (.*)")
    end
    if not path then
      path, lnum, col, msg = line:match("^%[ERROR%] (/.-%.%a+):%[(%d+),(%d+)%] (.*)")
    end
    if path then
      local key = table.concat({ path, lnum, col }, ":")
      if not seen[key] then
        seen[key] = true
        local item = { filename = path, lnum = tonumber(lnum), col = tonumber(col), text = msg, type = "E" }
        table.insert(state.errors, item)
      end
      return
    end

    -- The summary of a module. A summary of one class goes on: ", Time elapsed".
    -- Flaky tests passed when run again.
    local run_count, failures, errors, skipped, rest =
      line:match("^%[%u+%] Tests run: (%d+), Failures: (%d+), Errors: (%d+), Skipped: (%d+)(.*)$")
    if run_count and (rest == "" or rest:match("^, Flakes: %d+$")) then
      state.summaries = state.summaries + 1
      state.run = state.run + tonumber(run_count)
      state.failed = state.failed + tonumber(failures) + tonumber(errors)
      state.skipped = state.skipped + tonumber(skipped)
      return
    end

    -- A failed test, then the exception with its message, then the stack trace:
    -- "[ERROR] com.x.ATest.name -- Time elapsed: 0.008 s <<< FAILURE!" (Surefire 3.0.0),
    -- "[ERROR] com.x.ATest.name  Time elapsed: ..." (3.0.0-M5), "[ERROR] name  Time elapsed: ..." (2.22)
    local test = line:match("^%[ERROR%] (.-)%s+%-?%-?%s*Time elapsed: .* <<< %u+!$")
    if test then
      local name, text = test_function(test, fn_lines)
      -- Until a stack frame in the test file gives the line: the function name
      failure = { filename = run.file, lnum = name and fn_lines[name] or 1, text = text, type = "E" }
      message, in_trace, has_line = {}, false, false
      table.insert(state.failures, failure)
      return
    end
    if not failure then
      return
    end
    local frame_file, frame_line = line:match("^%s+at .*%(([^:()]+):(%d+)%)$")
    if frame_file then
      if not in_trace then
        -- "org.opentest4j.AssertionFailedError: expected: <4> but was: <3>", also on several lines
        local text = table.concat(message, " ")
        text = vim.trim(text:match("^[%w_.$]+: ?(.*)") or text)
        failure.text = text ~= "" and failure.text .. ": " .. text or failure.text
        in_trace = true
      end
      if frame_file == file_name and not has_line then
        failure.lnum, has_line = tonumber(frame_line), true
      end
    elseif not in_trace and not line:match("^%[%u+%]") then
      table.insert(message, line)
    else
      failure = nil
    end
  end

  return state
end

---@param run kotlin_test.Run
local function start(run)
  local cmd, root = maven_cmd(run.file, run.filter)
  if not cmd then
    vim.notify("Kotlin tests run with Maven, and no pom.xml is above " .. run.file, vim.log.levels.ERROR)
    return
  end
  vim.cmd("silent! wall")
  if last_task and last_task:is_running() then
    last_task:stop()
  end
  last_run = run
  local state = output_parser(run)
  local task = require("overseer").new_task({
    name = run.label,
    cmd = cmd,
    cwd = root,
    components = { "on_exit_set_status", { "unique", soft = true } },
  })
  last_task = task
  task:subscribe("on_output_lines", function(_, lines)
    for _, line in ipairs(lines) do
      state.add(line)
    end
  end)
  task:subscribe("on_complete", function(_, status)
    local STATUS = require("overseer.constants").STATUS
    if status == STATUS.CANCELED then
      return
    end
    if #state.errors > 0 then
      vim.fn.setqflist({}, " ", { title = run.label, items = state.errors })
      vim.notify(("Tests not run: compile errors (%d)"):format(#state.errors), vim.log.levels.ERROR)
      require("trouble").open({ mode = "quickfix", focus = false })
    elseif state.summaries > 0 then
      vim.fn.setqflist({}, " ", { title = run.label, items = state.failures })
      require("test_report").show(state.failed, state.run - state.failed - state.skipped, #state.failures > 0)
    elseif status == STATUS.SUCCESS then
      vim.notify("No tests ran: no test matches " .. run.filter, vim.log.levels.WARN)
    else
      vim.notify("Maven failed before the tests ran: see the output (Space t o)", vim.log.levels.ERROR)
      M.output()
    end
  end)
  task:start()
end

---@param filter string
---@return string "ATest, BTest" for "com.x.ATest,com.x.BTest"
local function short_name(filter)
  return table.concat(
    vim.tbl_map(function(item)
      -- No dots in JVM function names
      return item:match("([^.]+)$")
    end, vim.split(filter, ",", { plain = true })),
    ", "
  )
end

---@param buf integer
---@param filter? string
local function run_filter(buf, filter)
  if not filter then
    vim.notify("No test class in this file", vim.log.levels.WARN)
    return
  end
  start({ file = vim.api.nvim_buf_get_name(buf), filter = filter, label = "Test " .. short_name(filter) })
end

---@param nearest boolean the test or class at the cursor (outside a class: the file), else the file
function M.run(nearest)
  local buf = vim.api.nvim_get_current_buf()
  run_filter(buf, nearest and nearest_filter(buf) or file_filter(buf))
end

-- Asks for a class or test function of the file
function M.pick()
  local buf = vim.api.nvim_get_current_buf()
  local filters = find_tests(buf).filters
  if #filters == 0 then
    return run_filter(buf, nil)
  end
  vim.ui.select(filters, { prompt = "Test:", format_item = short_name }, function(filter)
    if filter then
      run_filter(buf, filter)
    end
  end)
end

function M.run_last()
  if last_run then
    start(last_run)
  else
    vim.notify("No Kotlin test ran yet", vim.log.levels.WARN)
  end
end

-- The output of the last test run, in a float that q or leaving it closes
function M.output()
  if last_task and not last_task:is_disposed() then
    last_task:open_output("float")
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = last_task:get_bufnr(), desc = "Close" })
  else
    vim.notify("No Kotlin test ran yet", vim.log.levels.WARN)
  end
end

return M
