-- dap-ui opens its panels as splits at the edges of the screen. When it closes
-- them, their space goes to the next window: with the Snacks explorer open,
-- each test run (`Space t t` runs in the debugger) makes the explorer 40
-- columns wider. Keep the size of the other windows before dap-ui opens, and
-- set it again after dap-ui closes.
--
-- A test run often ends in less than a second, and its panels would flash
-- open and closed. Open them for a test run only when it stops, for example
-- at a breakpoint.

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

---@type table<integer, { width: integer, height: integer }>?
local sizes

local function open()
  if sizes then
    return
  end
  sizes = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(win).relative == "" then
      sizes[win] = { width = vim.api.nvim_win_get_width(win), height = vim.api.nvim_win_get_height(win) }
    end
  end
  require("dapui").open()
end

local function close()
  require("dapui").close()
  for win, size in pairs(sizes or {}) do
    if vim.api.nvim_win_is_valid(win) then
      -- nvim 0.13 deprecates these for nvim_win_resize, which 0.12 doesn't have
      ---@diagnostic disable: deprecated
      vim.api.nvim_win_set_width(win, size.width)
      vim.api.nvim_win_set_height(win, size.height)
      ---@diagnostic enable: deprecated
    end
  end
  sizes = nil
end

return {
  {
    "rcarriga/nvim-dap-ui",
    keys = {
      {
        "<leader>du",
        function()
          if sizes then
            close()
          else
            open()
          end
        end,
        desc = "Dap UI",
      },
    },
    -- Replaces the config of the dap.core extra, which opens and closes dap-ui
    -- without keeping the window sizes.
    config = function(_, opts)
      local dap = require("dap")
      require("dapui").setup(opts)
      -- Test runs whose panels were opened: after Space d u closes them, a
      -- step must not open them again
      local opened = setmetatable({}, { __mode = "k" }) ---@type table<table, true>
      dap.listeners.after.event_initialized["dapui_config"] = function(session)
        if not is_test(session) then
          open()
        end
      end
      dap.listeners.after.event_stopped["dapui_config"] = function(session)
        if is_test(session) and not opened[session] then
          opened[session] = true
          open()
        end
      end
      dap.listeners.before.event_terminated["dapui_config"] = close
      dap.listeners.before.event_exited["dapui_config"] = close
    end,
  },
}
