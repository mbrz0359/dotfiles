-- Open a commit from a git log picker in Diffview. In the file and line logs,
-- show only that file, also under its old names.
local function diffview_commit(picker, item)
  picker:close()
  if not (item and item.commit) then
    return
  end
  local args = { "-C" .. vim.fn.fnameescape(item.cwd), item.commit .. "^!" }
  if item.file then
    table.insert(args, "--")
    for _, file in ipairs(item.files or { item.file }) do
      table.insert(args, vim.fn.fnameescape(file))
    end
  end
  vim.cmd("DiffviewOpen " .. table.concat(args, " "))
end

return {
  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        actions = { diffview_commit = diffview_commit },
        sources = {
          -- Show dotfiles such as .github. Snacks still leaves out .git. zellij
          -- takes Alt+h, so the picker's toggle doesn't work.
          files = { hidden = true },
          grep = { hidden = true },
          grep_word = { hidden = true },
          explorer = { hidden = true },
          -- Enter opens the commit in Diffview, not git checkout. In the file
          -- log, git checkout would overwrite the file with the old version.
          git_log = { confirm = "diffview_commit" },
          git_log_file = { confirm = "diffview_commit" },
          git_log_line = { confirm = "diffview_commit" },
        },
      },
    },
  },
}
