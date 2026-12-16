-- A git repository (one worktree) for the local review: git commands, the
-- versions of a file that a comment can be on, and the snapshot of the
-- working tree when a review is sent.
--
-- A rev is how a comment stores the version of its file: "worktree",
-- "index" or a commit ID. The working tree and the index change; a commit
-- doesn't.

---@class review.Repo
---@field root string the top level
---@field git_dir string
local Repo = {}
Repo.__index = Repo

-- The ref of the snapshot. It is per worktree, as the comments are.
Repo.SNAPSHOT = "refs/worktree/reviewed"

---@type table<string, review.Repo|false> by directory
local cache = {}

-- The repository of the directory, or nil outside one
---@param dir string
---@return review.Repo?
function Repo.of(dir)
  if cache[dir] == nil then
    local res = vim
      .system({ "git", "-C", dir, "rev-parse", "--show-toplevel", "--absolute-git-dir" }, { text = true })
      :wait()
    local out = res.code == 0 and vim.split(vim.trim(res.stdout), "\n") or {}
    cache[dir] = #out == 2 and setmetatable({ root = out[1], git_dir = out[2] }, Repo) or false
  end
  return cache[dir] or nil
end

---@param rev string
---@return "worktree"|"index"|"commit"
function Repo.kind(rev)
  return (rev == "worktree" or rev == "index") and rev or "commit"
end

-- Whether a file at the rev can change, so a comment on it can move
---@param rev string
function Repo.changes(rev)
  return Repo.kind(rev) ~= "commit"
end

---@class review.GitOpts
---@field env? table<string, string>
---@field stdin? string

-- Runs git at the top level. Returns its trimmed output, or nil and the error.
---@param args string[]
---@param opts? review.GitOpts
---@return string?, string?
function Repo:git(args, opts)
  opts = opts or {}
  local res = vim
    .system(vim.list_extend({ "git" }, args), { cwd = self.root, env = opts.env, stdin = opts.stdin, text = true })
    :wait()
  if res.code ~= 0 then
    return nil, vim.trim(res.stderr or "")
  end
  return vim.trim(res.stdout or "")
end

---@param path string
function Repo:abs(path)
  return self.root .. "/" .. path
end

-- The lines of the file at a rev that changes, as git sees them (Claude
-- reads the files, not the buffers). Nil for a commit.
---@param path string
---@param rev string
---@return string[]?
function Repo:lines(path, rev)
  local kind = Repo.kind(rev)
  if kind == "worktree" then
    local file = self:abs(path)
    return vim.fn.filereadable(file) == 1 and vim.fn.readfile(file) or {}
  elseif kind == "index" then
    local out = self:git({ "show", ":" .. path })
    return out and vim.split(out, "\n") or {}
  end
end

-- The commit of the last snapshot, or nil before the first review is sent
---@return string?
function Repo:snapshot_id()
  return (self:git({ "rev-parse", "-q", "--verify", Repo.SNAPSHOT }))
end

-- Whether the file in the working tree differs from the rev
---@param path string
---@param rev string "index" or a commit
function Repo:changed_since(path, rev)
  local args = { "diff", "--quiet" }
  if Repo.kind(rev) == "commit" then
    table.insert(args, rev)
  end
  vim.list_extend(args, { "--", path })
  return self:git(args) == nil
end

-- Where the review starts: the merge base with the upstream branch, or with
-- the default branch when there is none. With neither, HEAD: only the
-- uncommitted changes.
---@return string
function Repo:merge_base()
  local base = self:git({ "rev-parse", "--symbolic-full-name", "@{upstream}" })
    or self:git({ "symbolic-ref", "-q", "refs/remotes/origin/HEAD" })
  return base and self:git({ "merge-base", "HEAD", base }) or "HEAD"
end

-- Adds the untracked files to the index as intent-to-add (empty entries).
-- git diff <commit>, and so Diffview, sees no untracked files: without
-- this, a new file of the agent is missing from the review, and a file of
-- the snapshot that is still untracked shows as deleted. Ignored files stay
-- out.
function Repo:intent_to_add()
  local files = self:git({ "ls-files", "-z", "--others", "--exclude-standard" })
  if files and files ~= "" then
    local _, err = self:git(
      { "add", "--intent-to-add", "--pathspec-from-file=-", "--pathspec-file-nul" },
      { stdin = files }
    )
    if err then
      vim.notify("Review: can't add the untracked files: " .. err, vim.log.levels.WARN)
    end
  end
end

-- Saves the working tree, untracked files too, as a commit in SNAPSHOT. A
-- copy of the index keeps yours as it is and lets git skip the files that
-- didn't change.
---@return string? commit, string? err
function Repo:snapshot()
  local index = self:git({ "rev-parse", "--path-format=absolute", "--git-path", "index" })
  local tmp = self.git_dir .. "/review/index"
  vim.fn.mkdir(vim.fs.dirname(tmp), "p")
  os.remove(tmp)
  if index and vim.uv.fs_stat(index) then
    assert(vim.uv.fs_copyfile(index, tmp))
  end
  local env = { GIT_INDEX_FILE = tmp }
  local _, err = self:git({ "add", "-A" }, { env = env })
  local tree = not err and self:git({ "write-tree" }, { env = env })
  os.remove(tmp)
  if not tree then
    return nil, err or "git write-tree failed"
  end
  local args = { "commit-tree", "--no-gpg-sign", "-m", "Working tree at review", tree }
  local head = self:git({ "rev-parse", "-q", "--verify", "HEAD" })
  if head then
    vim.list_extend(args, { "-p", head })
  end
  local commit
  commit, err = self:git(args)
  if commit then
    _, err = self:git({ "update-ref", "-m", "review sent", Repo.SNAPSHOT, commit })
  end
  if err then
    return nil, err
  end
  return commit
end

return Repo
