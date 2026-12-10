-- Connects Claude Code to nvim (selection, diffs, diagnostics). The extra
-- loads it on its keys only; load it at start-up, so that its server runs and
-- Claude started in a zellij pane can connect with /ide.
-- Claude started here turns off its jdtls plugin. Its jdtls and nvim's build
-- the same project into the same files, rebuild on each other's writes and
-- make nvim unresponsive. Claude gets the Java diagnostics from nvim instead.
local settings = vim.json.encode({ enabledPlugins = { ["jdtls-lsp@claude-plugins-official"] = false } })

return {
  {
    "coder/claudecode.nvim",
    event = "VeryLazy",
    opts = {
      terminal_cmd = "claude --settings " .. vim.fn.shellescape(settings),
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
