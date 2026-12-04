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
    opts = {
      view = {
        -- Show added and deleted files in one window, not next to an empty
        -- pane. g<C-x> switches the panes between side by side and stacked.
        one_sided_layout = "raw",
      },
      hooks = {
        -- LazyVim turns off 'wrap' globally, and diff mode turns it off too
        diff_buf_win_enter = function()
          vim.opt_local.wrap = true
          vim.opt_local.linebreak = true
        end,
      },
    },
  },
}
