-- Connects Claude Code to nvim (selection, diffs, diagnostics). The extra
-- loads it on its keys only; load it at start-up, so that its server runs and
-- Claude started in a zellij pane can connect with /ide.
-- Mason puts its bin first on nvim's PATH. Put my scripts before it again, as
-- .zshrc does, so that Claude finds my jdtls wrapper and not Mason's jdtls.
return {
  {
    "coder/claudecode.nvim",
    event = "VeryLazy",
    opts = {
      env = { PATH = vim.fn.expand("~/.local/share/dotfiles/bin") .. ":" .. vim.env.PATH },
    },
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
