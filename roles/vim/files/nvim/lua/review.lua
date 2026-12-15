-- Review a GitHub PR in Diffview: comments go into your pending GitHub review,
-- and the open review threads show next to their lines. review-pr (zsh) opens
-- nvim with the PR in $REVIEW_PR (JSON):
--   repo     owner/name
--   number   the PR number
--   base     the merge base of the PR's base branch and head
--   head     the PR's head commit
--   worktree true when the PR is checked out here: the right pane is then the
--            working tree, not the head commit
-- The combined view is the whole PR as one diff, base to head. Only there do
-- the line numbers match the PR's diff on GitHub, so only there can you
-- comment and see threads. You can edit and delete your pending comments
-- there too. The submit, approve and reply actions are in the Snacks PR buffer
-- (M.open_pr).
local M = {}

local ns = vim.api.nvim_create_namespace("review_threads")

---@class review.Pr
---@field repo string
---@field number integer
---@field base string
---@field head string
---@field worktree boolean

---@return review.Pr?
function M.pr()
  if vim.g.review_pr == nil then
    local ok, pr = pcall(vim.json.decode, vim.env.REVIEW_PR or "")
    vim.g.review_pr = ok and type(pr) == "table" and pr or false
  end
  return vim.g.review_pr or nil
end

---@class review.Comment
---@field id string
---@field mine boolean you can edit it
---@field author string
---@field body string
---@field createdAt string
---@field state string

---@class review.Thread
---@field path string
---@field line? integer
---@field startLine? integer
---@field diffSide "LEFT"|"RIGHT"
---@field subjectType "LINE"|"FILE"
---@field comments review.Comment[]

---@type review.Thread[]
local threads = {}
---@type table<string, {LEFT: integer[][], RIGHT: integer[][]}> hunk line ranges by path
local hunks = {}

-- Runs a GitHub GraphQL query through gh. Strings go as -f, so a value that
-- starts with @ is not read as a file; numbers go as -F.
---@param query string
---@param vars table<string, string|integer|nil>
---@param cb fun(data: table)
local function graphql(query, vars, cb)
  local args = { "gh", "api", "graphql", "-f", "query=" .. query }
  for k, v in pairs(vars) do
    vim.list_extend(args, { type(v) == "number" and "-F" or "-f", ("%s=%s"):format(k, v) })
  end
  vim.system(args, { text = true }, function(res)
    vim.schedule(function()
      -- null becomes nil, not vim.NIL: a thread's line is null when it has none
      local ok, json = pcall(vim.json.decode, res.stdout or "", { luanil = { object = true, array = true } })
      if res.code ~= 0 or not ok or json.errors then
        local msg = ok and json.errors and json.errors[1].message or res.stderr
        vim.notify("GitHub: " .. vim.trim(msg or "request failed"), vim.log.levels.ERROR)
        return
      end
      cb(json.data)
    end)
  end)
end

---@param pr review.Pr
local function owner_name(pr)
  return pr.repo:match("^([^/]+)/(.+)$")
end

-- The Diffview DiffView of this tab when it shows the whole PR, else nil
---@return table?
local function combined_view()
  local pr = M.pr()
  local view = pr and require("diffview.lib").get_current_view()
  if not (pr and view and view:instanceof(require("diffview.scene.views.diff.diff_view").DiffView)) then
    return
  end
  local RevType = require("diffview.vcs.rev").RevType
  local right = view.right
  local head = right.type == RevType.COMMIT and right.commit == pr.head
  local worktree = right.type == RevType.LOCAL and pr.worktree
  if view.left.type == RevType.COMMIT and view.left.commit == pr.base and (head or worktree) then
    return view
  end
end

-- The line ranges of the PR's diff hunks in the file, on each side. GitHub
-- takes line comments only on these lines. A renamed file needs both paths,
-- or git sees a deleted file and an added one.
---@param pr review.Pr
---@param entry {path: string, oldpath?: string}
local function file_hunks(pr, entry)
  local key = entry.path .. "\0" .. (entry.oldpath or "")
  if hunks[key] then
    return hunks[key]
  end
  local ret = { LEFT = {}, RIGHT = {} }
  local args = { "git", "diff", "--no-color", "--no-ext-diff", "-M", "-U3", pr.base, pr.head, "--", entry.path }
  if entry.oldpath and entry.oldpath ~= entry.path then
    table.insert(args, entry.oldpath)
  end
  local out = vim.system(args, { text = true }):wait().stdout or ""
  for a, b, c, d in out:gmatch("\n@@ %-(%d+),?(%d*) %+(%d+),?(%d*) @@") do
    local la, lb = tonumber(a), tonumber(b ~= "" and b or "1")
    local ra, rb = tonumber(c), tonumber(d ~= "" and d or "1")
    if lb > 0 then
      table.insert(ret.LEFT, { la, la + lb - 1 })
    end
    if rb > 0 then
      table.insert(ret.RIGHT, { ra, ra + rb - 1 })
    end
  end
  hunks[key] = ret
  return ret
end

---@param ranges integer[][]
---@param from integer
---@param to integer
local function in_one_hunk(ranges, from, to)
  for _, r in ipairs(ranges) do
    if from >= r[1] and to <= r[2] then
      return true
    end
  end
  return false
end

-- The side ("LEFT" or "RIGHT") of the current window in a combined view and
-- the file entry it shows, else nil. GitHub names a thread on either side by
-- the file's path in the PR: for a renamed file, entry.path, not oldpath.
---@param view table
---@return ("LEFT"|"RIGHT")?, {path: string, oldpath?: string}?
local function current_side(view)
  local layout, win = view.cur_layout, vim.api.nvim_get_current_win()
  for symbol, side in pairs({ a = "LEFT", b = "RIGHT" }) do
    local w = layout[symbol]
    if w and w.id == win and view.cur_entry then
      return side, view.cur_entry
    end
  end
end

-- Shows the threads of the file in the buffer: a sign and the first comment
-- as virtual text. Resolved and outdated threads are not shown.
---@param buf integer
---@param side "LEFT"|"RIGHT"
---@param path string
local function decorate(buf, side, path)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local count = vim.api.nvim_buf_line_count(buf)
  for _, t in ipairs(threads) do
    local line = t.subjectType == "FILE" and 1 or t.line
    if
      t.path == path
      and type(line) == "number"
      and line <= count
      and (t.diffSide == side or t.subjectType == "FILE")
    then
      local first = t.comments[1]
      local pending = vim.iter(t.comments):any(function(c) ---@param c review.Comment
        return c.state == "PENDING"
      end)
      local text = ("💬 %d · %s: %s"):format(
        #t.comments,
        first.author,
        vim.fn.strcharpart((first.body:gsub("%s+", " ")), 0, 60)
      )
      vim.api.nvim_buf_set_extmark(buf, ns, line - 1, 0, {
        sign_text = "💬",
        sign_hl_group = pending and "DiagnosticWarn" or "DiagnosticInfo",
        virt_text = { { text .. (pending and " (pending)" or ""), "Comment" } },
        virt_text_pos = "eol",
      })
    end
  end
end

-- Decorates both panes of the combined view in this tab
local function decorate_view()
  local view = combined_view()
  if not view then
    return
  end
  for symbol, side in pairs({ a = "LEFT", b = "RIGHT" }) do
    local w = view.cur_layout[symbol]
    if w and w.file and w.file.bufnr and vim.api.nvim_buf_is_valid(w.file.bufnr) and view.cur_entry then
      decorate(w.file.bufnr, side, view.cur_entry.path)
    end
  end
end

-- For diffview.lua's diff_buf_win_enter hook. An error here must not stop
-- the hook, which also sets up the diff pane: it becomes a warning.
---@param buf integer
---@param ctx {symbol: string}
function M.on_diff_buf(buf, ctx)
  local ok, err = pcall(function()
    local view = combined_view()
    local side = ({ a = "LEFT", b = "RIGHT" })[ctx.symbol]
    local w = view and view.cur_layout[ctx.symbol]
    if view and side and w and w.file and w.file.bufnr == buf and view.cur_entry then
      decorate(buf, side, view.cur_entry.path)
    end
  end)
  if not ok then
    vim.notify("Review threads: " .. tostring(err), vim.log.levels.WARN)
  end
end

-- Gets the PR's node id, your pending review and the review threads
---@param cb? fun(data: table)
function M.refresh(cb)
  local pr = M.pr()
  if not pr then
    return
  end
  local owner, name = owner_name(pr)
  graphql(
    [[
query($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $number) {
      id
      reviews(states: PENDING, first: 1) { nodes { id } }
      reviewThreads(first: 100) {
        pageInfo { hasNextPage }
        nodes {
          isResolved isOutdated path line startLine diffSide subjectType
          comments(first: 100) {
            pageInfo { hasNextPage }
            nodes { id author { login } body createdAt state viewerCanUpdate }
          }
        }
      }
    }
  }
}]],
    { owner = owner, name = name, number = pr.number },
    function(data)
      local p = data.repository.pullRequest
      threads = {}
      local more = p.reviewThreads.pageInfo.hasNextPage
      for _, t in ipairs(p.reviewThreads.nodes) do
        -- A line thread with no line (null) has nowhere to show
        local placed = t.subjectType == "FILE" or type(t.line) == "number"
        if placed and not t.isResolved and not t.isOutdated and #t.comments.nodes > 0 then
          more = more or t.comments.pageInfo.hasNextPage
          -- The API gives author as { login = ... }, or null for a deleted user
          t.comments = vim.tbl_map(function(c)
            return {
              id = c.id,
              mine = c.viewerCanUpdate == true,
              author = vim.tbl_get(c, "author", "login") or "ghost",
              body = c.body,
              createdAt = c.createdAt,
              state = c.state,
            }
          end, t.comments.nodes)
          table.insert(threads, t)
        end
      end
      if more then
        vim.notify("The PR has more than 100 threads or comments in a thread: some are not shown", vim.log.levels.WARN)
      end
      decorate_view()
      if cb then
        cb(p)
      end
    end
  )
end

-- Opens a float to write a comment, and calls submit with its text on <C-s>.
-- With text, the float starts with it, in normal mode.
---@param title string
---@param submit fun(body: string)
---@param text? string
local function edit_comment(title, submit, text)
  local win = Snacks.win({
    title = " " .. title .. " ",
    footer = " <C-s> save to pending review · q cancel ",
    text = text and vim.split(text:gsub("\r", ""), "\n") or nil,
    width = 0.6,
    height = 0.3,
    border = "rounded",
    bo = { filetype = "markdown" },
    wo = { wrap = true, linebreak = true },
    keys = {
      q = "close",
      submit = {
        "<C-s>",
        function(self)
          local body = vim.trim(table.concat(vim.api.nvim_buf_get_lines(self.buf, 0, -1, false), "\n"))
          vim.cmd.stopinsert()
          self:close()
          if body ~= "" then
            submit(body)
          end
        end,
        mode = { "n", "i" },
      },
    },
  })
  vim.api.nvim_set_current_win(win.win)
  if not text then
    vim.cmd.startinsert()
  end
end

-- Adds a comment on the cursor line (or the selected lines) to your pending
-- review. A line outside the PR's hunks gets a comment on the file that
-- names the line.
function M.comment()
  local pr = M.pr()
  local view = combined_view()
  if not (pr and view) then
    vim.notify("Comments only in the combined view of the PR: <leader>rm switches to it", vim.log.levels.WARN)
    return
  end
  local side, entry = current_side(view)
  if not (side and entry) then
    vim.notify("Move to a diff pane first", vim.log.levels.WARN)
    return
  end
  local path = entry.path
  local from, to = vim.fn.line("v"), vim.fn.line(".")
  if vim.fn.mode():find("^[vV\22]") then
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  else
    from = to
  end
  from, to = math.min(from, to), math.max(from, to)
  local file_level = not in_one_hunk(file_hunks(pr, entry)[side], from, to)
  local lines = from == to and ("line %d"):format(to) or ("lines %d-%d"):format(from, to)
  -- On the left side, the line numbers are those of the old version
  if side == "LEFT" then
    lines = "old " .. lines
  end
  local where = ("%s %s"):format(path, lines)
  local title = file_level and ("Comment on %s (outside the diff: on the file)"):format(where)
    or ("Comment on %s"):format(where)

  edit_comment(title, function(body)
    M.refresh(function(p)
      local function add(review_id)
        local vars = { review = review_id, path = path, body = body }
        if file_level then
          vars.subject = "FILE"
          vars.body = ("%s:\n\n%s"):format((lines:gsub("^%l", string.upper)), body)
        else
          vars.subject = "LINE"
          vars.line, vars.side = to, side
          if from ~= to then
            vars.startLine, vars.startSide = from, side
          end
        end
        graphql(
          [[
mutation($review: ID!, $path: String!, $body: String!, $subject: PullRequestReviewThreadSubjectType,
         $line: Int, $side: DiffSide, $startLine: Int, $startSide: DiffSide) {
  addPullRequestReviewThread(input: {
    pullRequestReviewId: $review, path: $path, body: $body, subjectType: $subject,
    line: $line, side: $side, startLine: $startLine, startSide: $startSide
  }) { thread { id } }
}]],
          vars,
          function()
            vim.notify("Added to your pending review", vim.log.levels.INFO)
            M.refresh()
          end
        )
      end
      if p.reviews.nodes[1] then
        add(p.reviews.nodes[1].id)
      else
        graphql(
          [[
mutation($pr: ID!, $commit: GitObjectID!) {
  addPullRequestReview(input: { pullRequestId: $pr, commitOID: $commit }) { pullRequestReview { id } }
}]],
          { pr = p.id, commit = pr.head },
          function(data)
            add(data.addPullRequestReview.pullRequestReview.id)
          end
        )
      end
    end)
  end)
end

-- The threads on the cursor line of a diff pane in the combined view
---@return review.Thread[]
local function threads_on_line()
  local view = combined_view()
  local side, entry
  if view then
    side, entry = current_side(view)
  end
  if not (side and entry) then
    return {}
  end
  local path, line = entry.path, vim.fn.line(".")
  return vim.tbl_filter(function(t) ---@param t review.Thread
    local t_line = t.subjectType == "FILE" and 1 or t.line
    return t.path == path and t_line == line and (t.diffSide == side or t.subjectType == "FILE")
  end, threads)
end

-- Shows the threads on the cursor line in a float
function M.show_thread()
  local md = {}
  for _, t in ipairs(threads_on_line()) do
    for _, c in ipairs(t.comments) do
      local pending = c.state == "PENDING" and " (pending)" or ""
      vim.list_extend(md, { ("**%s** · %s%s"):format(c.author, c.createdAt:sub(1, 10), pending), "" })
      vim.list_extend(md, vim.split(c.body:gsub("\r", ""), "\n"))
      vim.list_extend(md, { "", "---", "" })
    end
  end
  if #md == 0 then
    vim.notify("No open thread on this line", vim.log.levels.INFO)
    return
  end
  Snacks.win({
    text = md,
    title = " Threads · <leader>rp to reply · <leader>re/rd edit/delete pending ",
    width = 0.6,
    height = 0.5,
    border = "rounded",
    bo = { filetype = "markdown" },
    wo = { wrap = true, linebreak = true, conceallevel = 2 },
    keys = { q = "close" },
  })
end

-- Calls cb with one of your pending comments on the cursor line. With more
-- than one, you select it first.
---@param cb fun(c: review.Comment)
local function pick_pending(cb)
  local mine = {}
  for _, t in ipairs(threads_on_line()) do
    for _, c in ipairs(t.comments) do
      if c.state == "PENDING" and c.mine then
        table.insert(mine, c)
      end
    end
  end
  if #mine == 0 then
    vim.notify("No pending comment of yours on this line", vim.log.levels.INFO)
  elseif #mine == 1 then
    cb(mine[1])
  else
    vim.ui.select(mine, {
      prompt = "Pending comment",
      format_item = function(c) ---@param c review.Comment
        return vim.fn.strcharpart((c.body:gsub("%s+", " ")), 0, 80)
      end,
    }, function(c)
      if c then
        cb(c)
      end
    end)
  end
end

-- Edits your pending comment on the cursor line
function M.edit()
  pick_pending(function(c)
    edit_comment("Edit pending comment", function(body)
      graphql(
        [[
mutation($id: ID!, $body: String!) {
  updatePullRequestReviewComment(input: { pullRequestReviewCommentId: $id, body: $body }) { clientMutationId }
}]],
        { id = c.id, body = body },
        function()
          vim.notify("Pending comment edited", vim.log.levels.INFO)
          M.refresh()
        end
      )
    end, c.body)
  end)
end

-- Deletes your pending comment on the cursor line, after you confirm
function M.delete()
  pick_pending(function(c)
    local preview = vim.fn.strcharpart((c.body:gsub("%s+", " ")), 0, 60)
    if vim.fn.confirm(("Delete pending comment %q?"):format(preview), "&Delete\n&Cancel", 2) ~= 1 then
      return
    end
    graphql(
      [[
mutation($id: ID!) {
  deletePullRequestReviewComment(input: { id: $id }) { clientMutationId }
}]],
      { id = c.id },
      function()
        vim.notify("Pending comment deleted", vim.log.levels.INFO)
        M.refresh()
      end
    )
  end)
end

-- Switches between the combined view and the PR's commits one by one
function M.toggle_mode()
  local pr = M.pr()
  if not pr then
    return
  end
  local view = require("diffview.lib").get_current_view()
  local to_history = combined_view() ~= nil
  if view then
    vim.cmd("DiffviewClose")
  end
  if to_history then
    vim.cmd(("DiffviewFileHistory --range=%s..%s"):format(pr.base, pr.head))
  else
    -- In a worktree, the right pane is the working tree: the real files, with the LSP
    vim.cmd("DiffviewOpen " .. (pr.worktree and pr.base or ("%s..%s"):format(pr.base, pr.head)))
  end
end

-- Opens the Snacks PR buffer: description, comments, checks, and the actions
-- to submit your review, approve and reply
function M.open_pr()
  local pr = M.pr()
  if pr then
    vim.cmd.tabedit(("gh://%s/pr/%d"):format(pr.repo, pr.number))
  end
end

-- The Diffview keymaps (view and panels) of the review
function M.keymaps()
  local function map(mode, lhs, fn, desc)
    return { mode, lhs, fn, { desc = desc } }
  end
  local common = {
    map("n", "<leader>rm", M.toggle_mode, "Review: combined or commit by commit"),
    map("n", "<leader>rp", M.open_pr, "Review: PR buffer (submit, approve, reply)"),
    map("n", "<leader>rr", M.refresh, "Review: refresh threads"),
  }
  return {
    view = vim.list_extend({
      map({ "n", "x" }, "<leader>rc", M.comment, "Review: comment"),
      map("n", "<leader>rd", M.delete, "Review: delete pending comment"),
      map("n", "<leader>re", M.edit, "Review: edit pending comment"),
      map("n", "<leader>rt", M.show_thread, "Review: show threads on line"),
    }, vim.deepcopy(common)),
    file_panel = vim.deepcopy(common),
    file_history_panel = vim.deepcopy(common),
  }
end

-- For diffview.lua's view_opened hook: gets the threads for a combined view
function M.on_view_opened()
  if combined_view() then
    M.refresh()
  end
end

return M
