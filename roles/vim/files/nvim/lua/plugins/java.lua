-- jdtls needs JDK 25, but java on PATH can be older: a project's mise config
-- can select JDK 17. Start jdtls with JDK 25, and register the installed JDKs
-- so that a JDK 17 project compiles against JDK 17 classes.

---@param version integer
---@return string? path of the JDK that mise installed, nil if none
local function jdk(version)
  local out = vim.fn.system({ "mise", "where", "java@zulu-" .. version })
  if vim.v.shell_error == 0 then
    return vim.trim(out)
  end
end

-- java/buildWorkspace result
local build_status = { failed = 0, succeeded = 1, with_error = 2, cancelled = 3 }

-- jdtls writes the test results to the dap REPL, which closes with the
-- debugger panels, and puts the failures in the quickfix list without opening
-- it. Show the counts in a notification (kept in the history, Space s n) and
-- the failures in Trouble. A run with no failures closes Trouble.
---@param items vim.quickfix.entry[] failures with a location
---@param tests { failed: boolean? }[]
local function after_test(items, tests)
  local failed = #vim.tbl_filter(function(test)
    return test.failed
  end, tests)
  local trouble = require("trouble")
  if failed == 0 then
    vim.notify(("Tests: ✓ %d passed"):format(#tests))
    trouble.close({ mode = "quickfix" })
    return
  end
  vim.notify(("Tests: ✗ %d failed, ✓ %d passed"):format(failed, #tests - failed), vim.log.levels.ERROR)
  if #items > 0 then
    trouble.open({ mode = "quickfix", focus = false })
  end
end

---@param run fun(opts: table) test command of jdtls.dap
---@return fun() run after all files are saved and jdtls built the workspace
local function with_build(run)
  return function()
    local buf = vim.api.nvim_get_current_buf()
    local client = vim.lsp.get_clients({ bufnr = buf, name = "jdtls" })[1]
    if not client then
      vim.notify("jdtls is not attached: tests not run", vim.log.levels.ERROR)
      return
    end
    vim.cmd("silent! wall")
    -- A jdtls method, not in nvim's list of LSP methods. false: incremental build.
    ---@diagnostic disable-next-line: param-type-mismatch
    client:request("java/buildWorkspace", false, function(err, result)
      if err or result == build_status.failed or result == build_status.cancelled then
        vim.notify("jdtls build failed: tests not run. See :JdtCompile full", vim.log.levels.ERROR)
        return
      end
      if result == build_status.with_error then
        vim.notify("The workspace has compile errors (Space x X)", vim.log.levels.WARN)
      end
      if vim.api.nvim_get_current_buf() == buf then
        run({ after_test = after_test })
      end
    end, buf)
  end
end

return {
  {
    "mfussenegger/nvim-jdtls",
    opts = function(_, opts)
      local runtimes = {}
      local jdk25
      for _, version in ipairs({ 11, 17, 21, 25 }) do
        local path = jdk(version)
        if path then
          table.insert(runtimes, { name = "JavaSE-" .. version, path = path, default = version == 21 })
        end
        if version == 25 then
          jdk25 = path
        end
      end
      opts.settings.java.configuration = { runtimes = runtimes }

      -- Don't search the workspace for main classes each time jdtls attaches
      -- to a buffer: on a large workspace this loads jdtls while it builds.
      -- :JdtUpdateDebugConfig adds the launch configurations on demand.
      opts.dap_main = false

      -- Send the settings in the initialize request too. Without them, jdtls
      -- imports a new workspace with default settings, then updates all Maven
      -- projects again when the settings arrive.
      opts.jdtls = function(config)
        config.init_options.settings = config.settings
        return config
      end

      if jdk25 then
        vim.list_extend(opts.cmd, { "--java-executable", jdk25 .. "/bin/java" })
      else
        vim.notify("JDK 25 not found with mise: jdtls starts with java from PATH", vim.log.levels.WARN)
      end

      -- The lang.java test mappings run the compiled classes in target/, which
      -- jdtls updates only when a file is saved. An unsaved change, or a build
      -- that did not finish, runs the old test, and it passes. Save all files
      -- and build the workspace first. These mappings replace neotest-java,
      -- which runs its own JUnit console jar: that jar needs Java 17, so
      -- JDK 11 projects failed.
      opts.on_attach = function(args)
        local jdtls_dap = require("jdtls.dap")
        require("which-key").add({
          mode = "n",
          buffer = args.buf,
          { "<leader>tt", with_build(jdtls_dap.test_class), desc = "Run All Test" },
          { "<leader>tr", with_build(jdtls_dap.test_nearest_method), desc = "Run Nearest Test" },
          { "<leader>tT", with_build(jdtls_dap.pick_test), desc = "Run Test" },
        })
      end
    end,
  },
}
