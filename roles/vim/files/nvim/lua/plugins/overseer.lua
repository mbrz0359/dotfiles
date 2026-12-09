-- Like :OverseerRun, but also asks when there is only one template: that
-- one would run at once. Searches like :OverseerRun, from the folder of the
-- current file.
local function run_template()
  local search = { dir = vim.fn.getcwd(), filetype = vim.bo.filetype }
  local file = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype == "" and file ~= "" then
    search.dir = vim.fn.fnamemodify(file, ":p:h")
  end
  require("overseer.template").list(search, function(templates)
    templates = vim.tbl_filter(function(tmpl)
      return not tmpl.hide
    end, templates)
    if #templates == 0 then
      vim.notify("No task templates found", vim.log.levels.WARN)
      return
    end
    vim.ui.select(templates, {
      prompt = "Task template:",
      kind = "overseer_template",
      format_item = function(tmpl)
        return tmpl.desc and string.format("%s (%s)", tmpl.name, tmpl.desc) or tmpl.name
      end,
    }, function(tmpl)
      if tmpl then
        require("overseer").run_task({ name = tmpl.name, search_params = search })
      end
    end)
  end)
end

return {
  {
    "stevearc/overseer.nvim",
    opts = {
      component_aliases = {
        -- The default components without on_complete_dispose, which removes
        -- a finished task from the task list 5 minutes after its output was
        -- seen. Finished tasks stay there to run again. A new run of the same
        -- task replaces the finished one, so each task is listed once.
        default = {
          "on_exit_set_status",
          "on_complete_notify",
          { "unique", soft = true },
        },
      },
    },
    keys = {
      { "<leader>oo", run_template, desc = "Run task" },
      -- Asks for a command and runs it as a task in the current folder
      { "<leader>os", "<cmd>OverseerShell<cr>", desc = "Run shell command" },
    },
  },
}
