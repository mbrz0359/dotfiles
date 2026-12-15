-- Commit from Diffview's file panel (diffview.lua): cc commits the staged
-- changes and ca amends the last commit. The message opens in a split, as
-- with git's editor: :wq commits, and :q! or an empty message cancels. git
-- commit runs in the background, as the hooks can take some time. When it
-- fails, its output opens in a window, and the next cc or ca starts from the
-- same message.
local M = {}

-- The message of the last failed commit, for each repository and mode
local kept = {} ---@type table<string, string[]>

---@param root string
---@param args string[]
---@return vim.SystemCompleted
local function git(root, args)
  return vim.system(vim.list_extend({ "git", "-C", root }, args), { text = true }):wait()
end

---@param lines string[]
---@return string[]
local function without_comments(lines)
  return vim.tbl_filter(function(line)
    return not line:match("^#")
  end, lines)
end

---@param output string
local function show_output(output)
  output = output:gsub("\27%[[%d;]*m", "")
  Snacks.win({
    text = vim.split(vim.trim(output), "\n"),
    title = " git commit failed ",
    title_pos = "center",
    border = "rounded",
    width = 0.8,
    height = 0.6,
    wo = { wrap = true },
  })
end

---@param root string
---@param path string
---@param amend boolean
local function commit(root, path, amend)
  local key = root .. (amend and ":amend" or "")
  local message = without_comments(vim.fn.readfile(path))
  if vim.trim(table.concat(message, "\n")) == "" then
    os.remove(path)
    Snacks.notify.warn("Commit cancelled: the message is empty", { title = "Git" })
    return
  end
  Snacks.notify("Committing…", { title = "Git" })
  local args = { "git", "commit", "--cleanup=strip", "--file", path }
  if amend then
    table.insert(args, "--amend")
  end
  vim.system(args, { cwd = root, text = true }, function(res)
    vim.schedule(function()
      os.remove(path)
      if res.code ~= 0 then
        kept[key] = message
        show_output(res.stdout .. res.stderr)
        Snacks.notify.error("Commit failed: " .. (amend and "ca" or "cc") .. " keeps the message", { title = "Git" })
        return
      end
      kept[key] = nil
      -- The first line, e.g. "[main 1a2b3c4] Subject"
      Snacks.notify(vim.split(res.stdout, "\n")[1], { title = "Git" })
      vim.cmd.checktime()
      if require("diffview.lib").get_current_view() then
        require("diffview.actions").refresh_files()
      end
    end)
  end)
end

---@param amend boolean
local function open(amend)
  local view = require("diffview.lib").get_current_view()
  local root = view and view.adapter.ctx.toplevel or LazyVim.root.git()
  local mode = amend and { "--amend" } or {}
  -- The status that git puts in its commit message template. Exit code 1:
  -- nothing to commit.
  local status = git(root, vim.list_extend({ "-c", "advice.statusHints=false", "commit", "--dry-run" }, mode))
  if status.code ~= 0 then
    local nothing = status.code == 1 and status.stderr == ""
    Snacks.notify.warn(
      nothing and "Nothing to commit: stage files with - or S" or vim.trim(status.stderr),
      { title = "Git" }
    )
    return
  end

  local key = root .. (amend and ":amend" or "")
  local message = kept[key]
  if not message then
    message = amend and vim.split(vim.trim(git(root, { "log", "-1", "--format=%B" }).stdout), "\n") or { "" }
  end
  local lines = vim.list_extend(vim.deepcopy(message), {
    "",
    "# Lines that start with '#' are left out. An empty message cancels the commit.",
    "#",
  })
  for _, line in ipairs(vim.split(vim.trim(status.stdout), "\n")) do
    table.insert(lines, line == "" and "#" or "# " .. line)
  end

  local path = vim.fn.tempname() .. "/COMMIT_EDITMSG"
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(lines, path)
  vim.cmd("botright 15split " .. vim.fn.fnameescape(path))
  local buf = vim.api.nvim_get_current_buf()
  vim.bo[buf].filetype = "gitcommit"
  vim.bo[buf].bufhidden = "wipe"

  local written = false
  vim.api.nvim_create_autocmd("BufWritePost", {
    buffer = buf,
    callback = function()
      written = true
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    once = true,
    callback = function()
      vim.schedule(function()
        if written then
          commit(root, path, amend)
        else
          os.remove(path)
        end
      end)
    end,
  })
  if message[1] == "" then
    vim.cmd.startinsert()
  end
end

function M.commit()
  open(false)
end

function M.amend()
  open(true)
end

return M
