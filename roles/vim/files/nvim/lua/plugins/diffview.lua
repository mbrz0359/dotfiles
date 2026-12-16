-- Review changes, branches and PRs: :DiffviewOpen main...HEAD
-- Maintained fork of sindrets/diffview.nvim, with the same commands.
-- review/ adds the review: comments on any diff, for a GitHub PR or an
-- agent's work, with the <leader>r keys.
-- The file panel gets cc (commit) and ca (amend), with fugitive.lua.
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
        keymaps = {
          file_panel = {
            -- botright: the message gets the full width, not a split of the narrow panel
            { "n", "cc", "<cmd>botright Git commit<cr>", { desc = "Commit the staged changes" } },
            { "n", "ca", "<cmd>botright Git commit --amend<cr>", { desc = "Amend the last commit" } },
          },
        },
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
            -- Less noise, as in delta: blank filler rows, not ╱, the real
            -- line numbers of each side, and no cursor line across the diff
            -- colors (only its number shows it)
            vim.opt_local.fillchars:append("diff: ")
            vim.opt_local.relativenumber = false
            vim.opt_local.cursorlineopt = "number"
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
            -- one_sided_layout shows a deleted file as a plain file. Color it
            -- as removed lines, or only the D in the file panel tells.
            -- Diffview reuses this window for the next added file.
            if ctx.layout_name == "diff1_raw" then
              local view = require("diffview.lib").get_current_view()
              if view and view.cur_entry and view.cur_entry.status == "D" then
                vim.opt_local.winhighlight:append(
                  "Normal:DiffOldLine,Comment:DiffComment,"
                    .. "LineNr:DiffDeletedLineNr,CursorLineNr:DiffDeletedCursorLineNr,"
                    .. "EndOfBuffer:DiffDeletedEndOfBuffer"
                )
              else
                -- A list of keys removes them from a map option. The type
                -- stubs allow only a string.
                ---@diagnostic disable-next-line: param-type-mismatch
                vim.opt_local.winhighlight:remove({ "Normal", "Comment", "LineNr", "CursorLineNr", "EndOfBuffer" })
              end
            end
          end,
        },
      }
    end,
  },
}
