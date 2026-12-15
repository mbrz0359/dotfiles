-- A test run (`Space t t` runs in the debugger) often ends in less than a
-- second, and dap-ui's panels would flash open and closed. Open them for a
-- test run only when it stops, for example at a breakpoint.

-- Main classes of the jdtls test runs: JUnit, and TestNG with and without the
-- java-test runner
local test_runners = {
  ["org.eclipse.jdt.internal.junit.runner.RemoteTestRunner"] = true,
  ["com.microsoft.java.test.runner.Launcher"] = true,
  ["org.testng.TestNG"] = true,
}

---@param session { config: { mainClass: string? } } nvim-dap session
local function is_test(session)
  return test_runners[session.config.mainClass] == true
end

return {
  {
    "rcarriga/nvim-dap-ui",
    -- Replaces the config of the dap.core extra, which opens dap-ui for each
    -- session
    config = function(_, opts)
      local dap, dapui = require("dap"), require("dapui")
      dapui.setup(opts)
      -- Test runs whose panels were opened: after Space d u closes them, a
      -- step must not open them again
      local opened = setmetatable({}, { __mode = "k" }) ---@type table<table, true>
      dap.listeners.after.event_initialized["dapui_config"] = function(session)
        if not is_test(session) then
          dapui.open()
        end
      end
      dap.listeners.after.event_stopped["dapui_config"] = function(session)
        if is_test(session) and not opened[session] then
          opened[session] = true
          dapui.open()
        end
      end
      dap.listeners.before.event_terminated["dapui_config"] = function()
        dapui.close()
      end
      dap.listeners.before.event_exited["dapui_config"] = function()
        dapui.close()
      end
    end,
  },
}
