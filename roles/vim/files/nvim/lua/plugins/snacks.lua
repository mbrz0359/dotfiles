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

-- In the explorer, opening a folder also opens each folder under it that is
-- the only entry of its parent, such as the package folders of a Java project
-- (com/example/app). Other items get the explorer's own confirm.
local function explorer_open_chain(picker, item, action)
  local actions = require("snacks.explorer.actions")
  local Tree = require("snacks.explorer.tree")
  local node = item and item.dir and Tree:find(item.file)
  if not node or node.open or picker.input.filter.meta.searching then
    return actions.actions.confirm(picker, item, action)
  end
  while true do
    Tree:expand(node)
    local children = vim.tbl_values(node.children)
    if #children ~= 1 or not children[1].dir then
      break
    end
    node = children[1]
  end
  Tree:open(node.path)
  actions.update(picker, { refresh = true })
end

return {
  {
    "folke/snacks.nvim",
    opts = {
      -- The Snacks default sections without the header, the LazyVim logo
      dashboard = {
        sections = {
          { section = "keys", gap = 1, padding = 1 },
          { section = "startup" },
        },
      },
      picker = {
        actions = { diffview_commit = diffview_commit, explorer_open_chain = explorer_open_chain },
        -- In the result list, such as the explorer, Alt+h moves to the split or
        -- zellij pane on the left (config/keymaps.lua). It does not hide dotfiles.
        win = { list = { keys = { ["<a-h>"] = false } } },
        sources = {
          -- Show dotfiles such as .github. Snacks still leaves out .git. Alt+h
          -- in the search field hides them: zellij passes it on to nvim, and the
          -- picker's own mapping comes before the global smart-splits one.
          files = { hidden = true },
          grep = { hidden = true },
          grep_word = { hidden = true },
          explorer = {
            hidden = true,
            win = { list = { keys = { ["<CR>"] = "explorer_open_chain", ["l"] = "explorer_open_chain" } } },
          },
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
