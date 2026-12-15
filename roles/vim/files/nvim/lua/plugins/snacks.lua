-- Open a commit from a git log picker in Diffview. With commits selected
-- (Tab), open the range from the oldest to the newest, both included. One
-- selected commit and the one under the cursor make the two ends. In the file
-- and line logs, show only that file, also under its old names.
local function diffview_commit(picker, item)
  local selected = vim.tbl_filter(function(it)
    return it.commit ~= nil
  end, picker:selected())
  picker:close()
  if not (item and item.commit) then
    return
  end
  if #selected == 1 and selected[1].commit ~= item.commit then
    table.insert(selected, item)
  elseif #selected < 2 then
    selected = { item }
  end
  -- The log lists the newest commit first
  table.sort(selected, function(a, b)
    return a.idx < b.idx
  end)
  local newest, oldest = selected[1], selected[#selected]
  -- The root commit has no parent: start from the empty tree
  local parent = vim.fn.system({ "git", "-C", item.cwd, "rev-parse", "-q", "--verify", oldest.commit .. "^" })
  local from = vim.v.shell_error == 0 and vim.trim(parent)
    or vim.trim(vim.fn.system({ "git", "-C", item.cwd, "hash-object", "-t", "tree", "/dev/null" }))
  local range = ("%s..%s"):format(from, newest.commit)
  local args = { "-C" .. vim.fn.fnameescape(item.cwd), range }
  if item.file then
    table.insert(args, "--")
    local files = {} ---@type table<string, boolean>
    for _, it in ipairs(selected) do
      for _, file in ipairs(it.files or { it.file }) do
        if not files[file] then
          files[file] = true
          table.insert(args, vim.fn.fnameescape(file))
        end
      end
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

-- Copy the full path or the name of the explorer item under the cursor to the
-- clipboard, like Space f y and Space f Y in a buffer (config/keymaps.lua).
local function explorer_copy_to_clipboard(name_only)
  return function(_, item)
    local path = Snacks.picker.util.path(item)
    if not path then
      return
    end
    local value = name_only and vim.fs.basename(path) or path
    vim.fn.setreg("+", value)
    Snacks.notify("Copied " .. (name_only and "name" or "path") .. ": " .. value)
  end
end

-- Check out the branch, also one from the remote. For a remote branch, git
-- switch creates the local tracking branch, or switches to it when it exists:
-- Snacks' own git_checkout fails then.
local function git_switch(picker, item)
  picker:close()
  if not (item and item.branch) then
    return
  end
  local branch = item.branch:gsub("^remotes/[^/]+/", "")
  Snacks.picker.util.cmd({ "git", "switch", branch }, function()
    Snacks.notify("Switched to " .. branch, { title = "Git" })
    vim.cmd.checktime()
  end, { cwd = item.cwd })
end

-- Tag the commit under the cursor. The name starts as the newest tag, to edit
-- its version. tag.gpgsign (git role) makes the tag signed and annotated, so
-- it needs a message, and git push sends it (push.followTags).
local function git_tag(picker, item)
  if not (item and item.commit) then
    return
  end
  picker:close()
  local describe = { "git", "describe", "--tags", "--abbrev=0", item.commit }
  local last = vim.system(describe, { cwd = item.cwd, text = true }):wait()
  vim.ui.input({ prompt = "Tag name: ", default = vim.trim(last.stdout or "") }, function(name)
    name = name and vim.trim(name)
    if not name or name == "" then
      return
    end
    vim.ui.input({ prompt = "Tag message: ", default = name }, function(message)
      if not message or message == "" then
        return
      end
      Snacks.picker.util.cmd({ "git", "tag", "--message", message, name, item.commit }, function()
        Snacks.notify(("Tagged %s as %s"):format(item.commit:sub(1, 7), name), { title = "Git" })
      end, { cwd = item.cwd })
    end)
  end)
end

-- Pick a branch, like Git Branches in IntelliJ. The list shows at once and
-- reloads when git fetch is done, to add branches new on the remote.
local function git_branches()
  local cwd = LazyVim.root.git()
  local picker = Snacks.picker.git_branches({ cwd = cwd })
  vim.system({ "git", "fetch", "--prune" }, { cwd = cwd, env = { GIT_TERMINAL_PROMPT = "0" } }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        Snacks.notify.warn("git fetch failed:\n" .. res.stderr, { title = "Git" })
      elseif not picker.closed then
        picker:refresh()
      end
    end)
  end)
end

return {
  {
    "folke/snacks.nvim",
    keys = {
      { "<leader>gc", git_branches, desc = "Git Branches" },
      -- No GitHub issue pickers: I don't use GitHub issues
      { "<leader>gi", false },
      { "<leader>gI", false },
    },
    opts = {
      -- The Snacks default sections without the header, the LazyVim logo
      dashboard = {
        sections = {
          { section = "keys", gap = 1, padding = 1 },
          { section = "startup" },
        },
      },
      picker = {
        actions = {
          diffview_commit = diffview_commit,
          explorer_copy_name = explorer_copy_to_clipboard(true),
          explorer_copy_path = explorer_copy_to_clipboard(false),
          explorer_open_chain = explorer_open_chain,
          git_switch = git_switch,
          git_tag = git_tag,
        },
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
            win = {
              list = {
                keys = {
                  ["<CR>"] = "explorer_open_chain",
                  ["l"] = "explorer_open_chain",
                  -- Y yanks to the clipboard, as everywhere (config/keymaps.lua)
                  ["Y"] = "explorer_copy_path",
                  ["<leader>fy"] = "explorer_copy_path",
                  ["<leader>fY"] = "explorer_copy_name",
                },
              },
            },
          },
          -- Enter opens the commit in Diffview, not git checkout. In the file
          -- log, git checkout would overwrite the file with the old version.
          -- Alt+t tags the commit.
          git_log = {
            confirm = "diffview_commit",
            win = {
              input = { keys = { ["<a-t>"] = { "git_tag", mode = { "n", "i" } } } },
              list = { keys = { ["<a-t>"] = "git_tag" } },
            },
          },
          git_log_file = { confirm = "diffview_commit" },
          git_log_line = { confirm = "diffview_commit" },
          -- Remote branches too, as the branches of a PR from GitHub
          git_branches = { all = true, confirm = "git_switch" },
          -- Space f p lists all projects in these folders, not only recent
          -- ones: ~/Workspace on my own hosts, IntelliJ's default folder on the
          -- work host. fd skips the folder that a host does not have. zsh sets
          -- PROJECT_ROOTS (projects.zsh), which review-pr also reads.
          projects = {
            dev = vim.env.PROJECT_ROOTS and vim.split(vim.env.PROJECT_ROOTS, ":", { trimempty = true })
              or { "~/Workspace", "~/IdeaProjects" },
          },
        },
      },
    },
  },
}
