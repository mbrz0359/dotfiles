-- Review changes, branches and PRs: :DiffviewOpen main...HEAD
-- Maintained fork of sindrets/diffview.nvim, with the same commands
return {
  {
    "dlyongemallo/diffview-plus.nvim",
    version = "*",
    cmd = { "DiffviewOpen", "DiffviewToggle", "DiffviewFileHistory", "DiffviewDiffFiles", "DiffviewLog" },
    keys = {
      { "<leader>gv", "<cmd>DiffviewToggle<cr>", desc = "Diffview Toggle" },
    },
    opts = {},
  },
}
