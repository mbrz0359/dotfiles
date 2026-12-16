-- Until which-key sets its key triggers, soon after start-up, nvim resolves
-- mappings itself. While it waits for the next key of <leader>ac, which-key
-- can't load, and after timeoutlen nvim runs the keys one by one: <leader>ac
-- typed right after start-up then does other things. Wait for the next key
-- without a time limit until the trigger on <leader> is set, or for 5 s (the
-- current buffer can have no such trigger, such as a terminal). Check every
-- 20 ms: the time limit comes back soon after which-key is ready, and the
-- check is cheap.
return {
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>r", group = "review" } } },
    init = function()
      local timeout = vim.o.timeout
      vim.o.timeout = false
      local timer = assert(vim.uv.new_timer())
      local deadline = vim.uv.hrtime() + 5e9
      timer:start(
        20,
        20,
        vim.schedule_wrap(function()
          local map = vim.fn.maparg(vim.g.mapleader, "n", false, true)
          local ready = map.desc and map.desc:find("which-key-trigger", 1, true)
          if (ready or vim.uv.hrtime() >= deadline) and not timer:is_closing() then
            timer:close()
            vim.o.timeout = timeout
          end
        end)
      )
    end,
  },
}
