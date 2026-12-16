-- The GitHub backend of the review (init.lua): comments go into your pending
-- GitHub review, and the open review threads show next to their lines.
-- review-pr (zsh) opens nvim with the PR in $REVIEW_PR (JSON):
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
-- (M.finish).
local dv = require("review.diffview")
local ui = require("review.ui")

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
  local view = pr and dv.view("diff")
  if not (pr and view) then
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
  local marks = {}
  for _, t in ipairs(threads) do
    local line = t.subjectType == "FILE" and 1 or t.line
    if t.path == path and type(line) == "number" and (t.diffSide == side or t.subjectType == "FILE") then
      local first = t.comments[1]
      table.insert(marks, {
        line = line,
        count = #t.comments,
        author = first.author,
        body = first.body,
        pending = vim.iter(t.comments):any(function(c) ---@param c review.Comment
          return c.state == "PENDING"
        end),
      })
    end
  end
  ui.decorate(buf, ns, marks)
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

-- For diffview.lua's diff_buf_win_enter hook (init.lua)
---@param buf integer
---@param ctx {symbol: string}
function M.on_diff_buf(buf, ctx)
  local view = combined_view()
  local side = ({ a = "LEFT", b = "RIGHT" })[ctx.symbol]
  local w = view and view.cur_layout[ctx.symbol]
  if view and side and w and w.file and w.file.bufnr == buf and view.cur_entry then
    decorate(buf, side, view.cur_entry.path)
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

-- Adds a comment on the cursor line (or the selected lines) to your pending
-- review. A line outside the PR's hunks gets a comment on the file that
-- names the line.
function M.comment()
  local pr = M.pr()
  local view = combined_view()
  if not (pr and view) then
    vim.notify("Comments only in the combined view of the PR: <leader>rv opens it", vim.log.levels.WARN)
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

  ui.edit_comment(title, function(body)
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

-- The comments of the threads, for the float and the picker
---@param ts review.Thread[]
---@return review.ShownComment[]
local function shown(ts)
  local out = {}
  for _, t in ipairs(ts) do
    for _, c in ipairs(t.comments) do
      local state = c.createdAt:sub(1, 10) .. (c.state == "PENDING" and " (pending)" or "")
      table.insert(out, { author = c.author, state = state, body = c.body })
    end
  end
  return out
end

-- Shows the threads on the cursor line in a float
function M.show_thread()
  ui.show(shown(threads_on_line()), "Threads · <leader>rp to reply · <leader>re/rd edit/delete pending")
end

-- Your pending comments in the threads
---@param ts review.Thread[]
---@return review.Comment[]
local function my_pending(ts)
  local mine = {}
  for _, t in ipairs(ts) do
    for _, c in ipairs(t.comments) do
      if c.state == "PENDING" and c.mine then
        table.insert(mine, c)
      end
    end
  end
  return mine
end

---@param c review.Comment
local function edit(c)
  ui.edit_comment("Edit pending comment", function(body)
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
end

---@param c review.Comment
local function delete(c)
  if not ui.confirm_delete(c.body) then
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
end

-- Edits your pending comment on the cursor line
function M.edit()
  ui.select_pending(my_pending(threads_on_line()), edit)
end

-- Deletes your pending comment on the cursor line, after you confirm
function M.delete()
  ui.select_pending(my_pending(threads_on_line()), delete)
end

-- Opens the combined view: the whole PR as one diff. With path, it shows
-- that file first.
---@param path? string
local function open_combined(path)
  local pr = assert(M.pr())
  dv.close()
  -- In a worktree, the right pane is the working tree: the real files, with the LSP
  local args = { pr.worktree and pr.base or ("%s..%s"):format(pr.base, pr.head) }
  if path then
    table.insert(args, "--selected-file=" .. path)
  end
  require("diffview").open(args)
end

-- Switches between the combined view and the PR's commits one by one
function M.toggle_mode()
  local pr = M.pr()
  if not pr then
    return
  end
  if combined_view() then
    dv.close()
    vim.cmd(("DiffviewFileHistory --range=%s..%s"):format(pr.base, pr.head))
  else
    open_combined()
  end
end

-- Opens the combined view, if this tab doesn't show it
function M.open_view()
  if M.pr() and not combined_view() then
    open_combined()
  end
end

-- Goes to the thread in the combined view
---@param t review.Thread
local function jump(t)
  local view = combined_view()
  if view then
    view:set_file_by_path(t.path, true)
  else
    open_combined(t.path)
  end
  local symbol = t.diffSide == "LEFT" and t.subjectType ~= "FILE" and "a" or "b"
  dv.go_to(t.path, t.subjectType == "FILE" and 1 or t.line or 1, function(file)
    return file.symbol == symbol
  end)
end

-- Lists the open threads of the PR in a picker
function M.pick()
  M.refresh(function()
    local items = {}
    for _, t in ipairs(threads) do
      local first = t.comments[1]
      local where = t.subjectType == "FILE" and t.path
        or ("%s:%d%s"):format(t.path, t.line, t.diffSide == "LEFT" and " (old)" or "")
      table.insert(items, {
        text = where .. " " .. first.author .. " " .. first.body,
        where = where,
        summary = ("%s: %s"):format(first.author, ui.one_line(first.body, 80)),
        pending = #my_pending({ t }) > 0,
        preview = { text = table.concat(ui.comments_md(shown({ t })), "\n"), ft = "markdown", loc = false },
        thread = t,
      })
    end
    ui.pick(items, {
      jump = function(item)
        jump(item.thread)
      end,
      edit = function(item)
        ui.select_pending(my_pending({ item.thread }), edit)
      end,
      delete = function(item)
        ui.select_pending(my_pending({ item.thread }), delete)
      end,
    })
  end)
end

-- Opens the Snacks PR buffer: description, comments, checks, and the actions
-- to submit your review, approve and reply
function M.finish()
  local pr = M.pr()
  if pr then
    vim.cmd.tabedit(("gh://%s/pr/%d"):format(pr.repo, pr.number))
  end
end

-- For diffview.lua's view_opened hook: gets the threads for a combined view
function M.on_view_opened()
  if combined_view() then
    M.refresh()
  end
end

return M
