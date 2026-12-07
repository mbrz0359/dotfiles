-- Connects Claude Code to nvim (selection, diffs, diagnostics). The extra
-- loads it on its keys only; load it at start-up, so that its server runs and
-- Claude started in a zellij pane can connect with /ide.
return {
  {
    "coder/claudecode.nvim",
    event = "VeryLazy",
    keys = {
      -- The extra adds this for other file explorers, not LazyVim's default
      {
        "<leader>as",
        "<cmd>ClaudeCodeTreeAdd<cr>",
        desc = "Add file",
        ft = "snacks_picker_list",
      },
    },
  },
}
