-- Review changes, branches and PRs: :DiffviewOpen main...HEAD
-- Maintained fork of sindrets/diffview.nvim, with the same commands.
-- review.lua adds GitHub PR review: comments, threads and <leader>r keys.
return {
  {
    "dlyongemallo/diffview-plus.nvim",
    version = "*",
    cmd = { "DiffviewOpen", "DiffviewToggle", "DiffviewFileHistory", "DiffviewDiffFiles", "DiffviewLog" },
    keys = {
      { "<leader>gv", "<cmd>DiffviewToggle<cr>", desc = "Diffview Toggle" },
    },
    opts = function()
      local review = require("review")
      return {
        keymaps = review.keymaps(),
        view = {
          -- Show added and deleted files in one window, not next to an empty
          -- pane. g<C-x> switches the panes between side by side and stacked.
          one_sided_layout = "raw",
        },
        hooks = {
          view_opened = review.on_view_opened,
          diff_buf_win_enter = function(bufnr, _, ctx)
            review.on_diff_buf(bufnr, ctx)
            -- LazyVim turns off 'wrap' globally, and diff mode turns it off too
            vim.opt_local.wrap = true
            vim.opt_local.linebreak = true
            -- Red in the old pane and green in the new pane, as in delta. Vim
            -- colors a line that only one side has with DiffAdd, also in the
            -- old pane, where the line was removed. The filler rows facing it
            -- (DiffDelete) carry no text, so they stay dim.
            local winhl = ({
              a = { DiffAdd = "DiffOldLine", DiffChange = "DiffOldChange", DiffText = "DiffOldText" },
              b = { DiffChange = "DiffNewChange", DiffText = "DiffNewText" },
            })[ctx.symbol]
            if winhl and ctx.layout_name:match("^diff2") then
              winhl.DiffDelete = "DiffFiller"
              -- Comments must stay readable on the red and green. The
              -- treesitter @comment groups link to Comment, so they follow.
              winhl.Comment = "DiffComment"
              vim.opt_local.winhighlight:append(winhl)
            end
          end,
        },
      }
    end,
  },
}
