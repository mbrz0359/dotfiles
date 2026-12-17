-- The local backend of the review (init.lua), for changes that are not a
-- GitHub PR, such as an agent's work. It works in every Diffview and in file
-- buffers. The comments stay on this machine (store.lua) until you finish
-- the review: that sends them all to the Claude terminal as one prompt.
-- At that time, a snapshot of the working tree (repo.lua) is saved, and the
-- comments go with it: they show on its side of the "since last review"
-- view, where their lines are exact, until the next review is sent.
local Repo = require("review.repo")
local Store = require("review.store")
local dv = require("review.diffview")
local ui = require("review.ui")

local M = {}

local ns = vim.api.nvim_create_namespace("review_local")

-- The rev of a Diffview file as a comment stores it (repo.lua), or nil for
-- one that can't have comments, such as a merge stage
---@param rev table Diffview Rev
---@return string?
local function rev_of(rev)
  local RevType = require("diffview.vcs.rev").RevType
  if rev.type == RevType.LOCAL then
    return "worktree"
  elseif rev.type == RevType.COMMIT then
    return rev.commit
  elseif rev.type == RevType.STAGE and rev.stage == 0 then
    return "index"
  end
end

---@class review.local.Loc: review.Anchor
---@field repo review.Repo

-- The file, and its version, that the buffer shows: a Diffview pane, or a
-- file of the working tree
---@param buf integer
---@return review.local.Loc?
local function location(buf)
  -- Diffview knows its files by buffer number, not by 0
  buf = buf == 0 and vim.api.nvim_get_current_buf() or buf
  local name = vim.api.nvim_buf_get_name(buf)
  if name:match("^diffview://") then
    local view = dv.view()
    local file = view and dv.file_in_buf(view, buf)
    local rev = file and rev_of(file.rev)
    if not (view and file and rev) then
      return
    end
    local repo = Repo.of(dv.toplevel(view))
    return repo and { repo = repo, path = file.path, rev = rev } or nil
  end
  if name == "" or vim.bo[buf].buftype ~= "" then
    return
  end
  local repo = Repo.of(vim.fs.dirname(name))
  -- git gives the real path of the top level; the buffer can have a symlink in its name
  local path = repo and vim.fs.relpath(repo.root, vim.uv.fs_realpath(name) or name)
  return path and { repo = repo, path = path, rev = "worktree" } or nil
end

-- The repository of the review: the one of the current Diffview, file or
-- directory
---@return review.Repo?
local function current_repo()
  local view = dv.view()
  if view then
    return Repo.of(dv.toplevel(view))
  end
  local loc = location(0)
  return loc and loc.repo or Repo.of(vim.fn.getcwd())
end

---@param repo review.Repo
---@param rev string
local function rev_label(repo, rev)
  local kind = Repo.kind(rev)
  if kind == "worktree" then
    return ""
  elseif kind == "index" then
    return " (staged)"
  elseif rev == repo:snapshot_id() then
    return (" (last review, commit %s)"):format(rev:sub(1, 10))
  end
  return (" (commit %s)"):format(rev:sub(1, 10))
end

---@param repo review.Repo
---@param c review.local.Comment
local function describe(repo, c)
  local lines = c.line == c.end_line and tostring(c.line) or ("%d-%d"):format(c.line, c.end_line)
  return ("%s:%s%s"):format(c.path, lines, rev_label(repo, c.rev))
end

-- All comments of the repository, at their lines in the files on disk
---@param repo review.Repo
local function place_all(repo)
  return Store.of(repo):place(function(a)
    return repo:lines(a.path, a.rev)
  end)
end

-- The comments of the file in the buffer, at the lines where their text is
-- in the buffer
---@param buf integer
---@return review.local.Placed[], review.local.Loc?
local function place_in_buf(buf)
  local loc = location(buf)
  if not loc then
    return {}
  end
  local placed = Store.of(loc.repo):place(function()
    return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  end, function(c)
    return c.path == loc.path and c.rev == loc.rev
  end)
  return placed, loc
end

-- Shows the comments of the file in the buffer: a sign and the comment as
-- virtual text, on the last line of the comment, as GitHub does
---@param buf integer
local function decorate(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local marks = {}
  for _, p in ipairs((place_in_buf(buf))) do
    if not p.outdated then
      local c = p.comment
      table.insert(marks, { line = c.end_line, count = 1, author = "you", body = c.body, pending = p.pending })
    end
  end
  ui.decorate(buf, ns, marks)
end

-- Decorates the windows of this tab. The location of a Diffview buffer comes
-- from the view of the current tab.
function M.decorate_all()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    decorate(vim.api.nvim_win_get_buf(win))
  end
end

-- For diffview.lua's diff_buf_win_enter hook (init.lua)
---@param buf integer
function M.on_diff_buf(buf)
  decorate(buf)
end

-- The comments on the cursor line
---@return review.local.Placed[], review.local.Loc?
local function on_line()
  local line = vim.fn.line(".")
  local placed, loc = place_in_buf(0)
  return vim.tbl_filter(function(p) ---@param p review.local.Placed
    return not p.outdated and line >= p.comment.line and line <= p.comment.end_line
  end, placed),
    loc
end

-- Adds a comment on the cursor line (or the selected lines) to the pending
-- review
function M.comment()
  local loc = location(0)
  if not loc then
    vim.notify("Comments only on a file of a git repository, or a pane of Diffview", vim.log.levels.WARN)
    return
  end
  local from, to = vim.fn.line("v"), vim.fn.line(".")
  if vim.fn.mode():find("^[vV\22]") then
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  else
    from = to
  end
  from, to = math.min(from, to), math.max(from, to)
  ---@type review.local.Comment
  local c = {
    id = 0,
    path = loc.path,
    rev = loc.rev,
    line = from,
    end_line = to,
    text = vim.api.nvim_buf_get_lines(0, from - 1, to, false),
    body = "",
  }
  ui.edit_comment("Comment on " .. describe(loc.repo, c), function(body)
    c.body = body
    Store.of(loc.repo):add(c)
    vim.notify("Added to your pending review", vim.log.levels.INFO)
    M.decorate_all()
  end)
end

---@param p review.local.Placed
---@return review.ShownComment
local function shown(p)
  return { author = "you", state = p.pending and "pending" or "sent to Claude", body = p.comment.body }
end

-- Shows the comments on the cursor line in a float
function M.show_thread()
  ui.show(vim.tbl_map(shown, (on_line())), "Comments · <leader>re/rd edit/delete pending · <leader>rp finish")
end

---@param repo review.Repo
---@param c review.local.Comment
local function edit(repo, c)
  ui.edit_comment("Edit pending comment", function(body)
    Store.of(repo):update(c.id, function(list, i)
      list[i].body = body
    end)
    M.decorate_all()
    vim.notify("Pending comment edited", vim.log.levels.INFO)
  end, c.body)
end

---@param repo review.Repo
---@param c review.local.Comment
local function delete(repo, c)
  if ui.confirm_delete(c.body) then
    Store.of(repo):update(c.id, function(list, i)
      table.remove(list, i)
    end)
    M.decorate_all()
    vim.notify("Pending comment deleted", vim.log.levels.INFO)
  end
end

-- Calls fn with the repository and your pending comment on the cursor line
---@param fn fun(repo: review.Repo, c: review.local.Comment)
local function with_pending_on_line(fn)
  local placed, loc = on_line()
  local pending = vim.tbl_map(
    function(p) ---@param p review.local.Placed
      return p.comment
    end,
    vim.tbl_filter(function(p) ---@param p review.local.Placed
      return p.pending
    end, placed)
  )
  ui.select_pending(pending, function(c)
    fn(assert(loc).repo, c)
  end)
end

-- Edits your pending comment on the cursor line
function M.edit()
  with_pending_on_line(edit)
end

-- Deletes your pending comment on the cursor line, after you confirm
function M.delete()
  with_pending_on_line(delete)
end

-- Opens a diff of rev against the working tree. Untracked files are added
-- as intent-to-add first, or the diff leaves them out (repo.lua).
---@param repo review.Repo
---@param rev? string a commit; nil for the index
---@param path? string the file to show first
local function open_diff(repo, rev, path)
  repo:intent_to_add()
  dv.close()
  local args = { "-C" .. repo.root }
  if rev then
    table.insert(args, 1, rev)
  end
  if path then
    table.insert(args, "--selected-file=" .. path)
  end
  require("diffview").open(args)
end

-- Opens the combined view: everything since the merge base, the working
-- tree on the right
function M.open_view()
  local repo = current_repo()
  if not repo then
    vim.notify("Not in a git repository", vim.log.levels.WARN)
    return
  end
  open_diff(repo, repo:merge_base())
end

-- Switches between the combined view and the commits one by one
function M.toggle_mode()
  local repo = current_repo()
  if not repo then
    return
  end
  if dv.view("history") then
    return M.open_view()
  end
  local base = repo:merge_base()
  if base == repo:git({ "rev-parse", "HEAD" }) then
    vim.notify("No commits since the upstream branch: only uncommitted changes", vim.log.levels.INFO)
    return
  end
  dv.close()
  vim.cmd(("DiffviewFileHistory -C%s --range=%s..HEAD"):format(vim.fn.fnameescape(repo.root), base))
end

-- Opens the changes since the snapshot of the last review
function M.since_last()
  local repo = current_repo()
  if not (repo and repo:snapshot_id()) then
    vim.notify("No review sent in this worktree yet", vim.log.levels.INFO)
    return
  end
  open_diff(repo, Repo.SNAPSHOT)
end

-- Goes to the comment: in the current Diffview when it shows the comment's
-- version of the file. Else in a diff of that version against the working
-- tree, or, when the file is the same in both, in the file.
---@param repo review.Repo
---@param c review.local.Comment
local function jump(repo, c)
  local function matches(file)
    return rev_of(file.rev) == c.rev
  end
  local view = dv.view("diff")
  if view and (rev_of(view.left) == c.rev or rev_of(view.right) == c.rev) and dv.has_path(view, c.path) then
    view:set_file_by_path(c.path, true)
    return dv.go_to(c.path, c.end_line, matches)
  end
  repo:intent_to_add()
  if c.rev == "worktree" or not repo:changed_since(c.path, c.rev) then
    local cmd = dv.view() and "tabedit" or "edit"
    vim.cmd(("%s +%d %s"):format(cmd, c.end_line, vim.fn.fnameescape(repo:abs(c.path))))
    return
  end
  open_diff(repo, Repo.kind(c.rev) == "commit" and c.rev or nil, c.path)
  dv.go_to(c.path, c.end_line, matches)
end

-- The prompt for one comment: where, and the comment. The code goes only
-- when with_code is set, or when the comment is outdated: then the lines no
-- longer show the code it is on.
---@param repo review.Repo
---@param n integer
---@param p review.local.Placed
---@param with_code? boolean
local function prompt_section(repo, n, p, with_code)
  local c = p.comment
  local head = ("## %d. `%s`"):format(n, describe(repo, c))
  if p.outdated then
    head = head .. " (outdated: this code changed after the comment)"
  end
  local md = { head, "" }
  if with_code or p.outdated then
    local ft = vim.filetype.match({ filename = c.path }) or ""
    table.insert(md, "```" .. ft)
    vim.list_extend(md, c.text)
    vim.list_extend(md, { "```", "" })
  end
  return vim.list_extend(md, vim.split(c.body, "\n"))
end

-- Lists the comments of the review in a picker: pending, outdated, and the
-- ones sent with the last review
function M.pick()
  local repo = current_repo()
  if not repo then
    return
  end
  local items = {}
  for _, p in ipairs(place_all(repo)) do
    local where = describe(repo, p.comment) .. (p.outdated and " (outdated)" or "")
    local md = prompt_section(repo, #items + 1, p, true)
    table.insert(md, 2, "")
    table.insert(md, 3, p.pending and "Pending" or "Sent to Claude")
    table.insert(items, {
      text = where .. " " .. p.comment.body,
      where = where,
      summary = ui.one_line(p.comment.body, 80),
      pending = p.pending,
      preview = { text = table.concat(md, "\n"), ft = "markdown", loc = false },
      placed = p,
    })
  end
  local function if_pending(fn)
    return function(item)
      if item.placed.pending then
        fn(repo, item.placed.comment)
      else
        vim.notify("This comment was sent to Claude", vim.log.levels.INFO)
      end
    end
  end
  ui.pick(items, {
    jump = function(item)
      jump(repo, item.placed.comment)
    end,
    edit = if_pending(edit),
    delete = if_pending(delete),
  })
end

-- Sends the prompt to the Claude terminal. Then the pending comments go with
-- a snapshot of the working tree.
---@param repo review.Repo
---@param text string
---@return boolean sent
local function send(repo, text)
  local ok, terminal = pcall(require, "claudecode.terminal")
  if not (ok and terminal.send_to_terminal(text)) then
    vim.notify("No Claude terminal: start Claude (<leader>ac), then press <C-s> again", vim.log.levels.WARN)
    return false
  end
  local store = Store.of(repo)
  local pending = vim.tbl_filter(function(p) ---@param p review.local.Placed
    return p.pending
  end, place_all(repo))
  local commit, err = repo:snapshot()
  if not commit then
    vim.notify("Sent to Claude, but the snapshot failed: " .. tostring(err), vim.log.levels.ERROR)
  end
  store.submitted = {}
  if commit then
    for _, p in ipairs(pending) do
      if p.comment.rev == "worktree" then
        p.comment.rev = commit
      end
      table.insert(store.submitted, p.comment)
    end
  end
  store.pending = {}
  store:save()
  M.decorate_all()
  vim.notify(("Sent %d comments to Claude"):format(#pending), vim.log.levels.INFO)
  return true
end

-- Opens a float with the prompt for Claude: your pending comments and where
-- they are. Edit it as you like. <C-s> sends it and D discards the
-- review.
function M.finish()
  local repo = current_repo()
  if not repo then
    return
  end
  local pending = vim.tbl_filter(function(p) ---@param p review.local.Placed
    return p.pending
  end, place_all(repo))
  if #pending == 0 then
    vim.notify("No pending comments", vim.log.levels.INFO)
    return
  end
  local md = {}
  for i, p in ipairs(pending) do
    if i > 1 then
      table.insert(md, "")
    end
    vim.list_extend(md, prompt_section(repo, i, p))
  end
  ui.float({
    title = ("Finish your review: %d comments"):format(#pending),
    footer = "<C-s> send to Claude · D discard the review · q close",
    text = md,
    size = 0.7,
    keys = {
      send = {
        "<C-s>",
        function(self)
          vim.cmd.stopinsert()
          if send(repo, ui.text(self)) then
            self:close()
          end
        end,
        mode = { "n", "i" },
      },
      discard = {
        "D",
        function(self)
          if vim.fn.confirm("Discard all pending comments?", "&Discard\n&Cancel", 2) == 1 then
            local store = Store.of(repo)
            store.pending = {}
            store:save()
            self:close()
            M.decorate_all()
            vim.notify("Pending review discarded", vim.log.levels.INFO)
          end
        end,
      },
    },
  })
end

-- Reads the comments again and redraws them
function M.refresh()
  Store.forget()
  M.decorate_all()
end

-- Redraws the comments of a file when it shows, changes or is saved, also
-- when Claude changed it. The windows of start-up are already open.
function M.setup()
  local group = vim.api.nvim_create_augroup("review_local", { clear = true })
  vim.api.nvim_create_autocmd({ "BufWinEnter", "BufWritePost", "FileChangedShellPost", "TextChanged" }, {
    group = group,
    callback = function(ev)
      decorate(ev.buf)
    end,
  })
  vim.api.nvim_create_autocmd("TabEnter", { group = group, callback = M.decorate_all })
  M.decorate_all()
end

return M
