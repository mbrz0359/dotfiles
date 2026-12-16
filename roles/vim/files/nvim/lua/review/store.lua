-- The comments of the local review of one repository, in
-- <git dir>/review/pending.json: the pending ones, and the ones sent with
-- the last review.
--
-- A comment keeps the text of its lines. On a file that changes (see
-- Repo.changes), the comment moves with its text, up to MOVE lines away;
-- when the text changes, the comment is outdated, as on GitHub.
local Repo = require("review.repo")

local MOVE = 20

---@class review.Anchor
---@field path string from the top level
---@field rev string see repo.lua

---@class review.local.Comment: review.Anchor
---@field id integer
---@field line integer
---@field end_line integer
---@field text string[] the lines when you wrote the comment
---@field body string

-- A comment at the lines where its text is now
---@class review.local.Placed
---@field comment review.local.Comment
---@field outdated boolean
---@field pending boolean

---@class review.local.Store
---@field repo review.Repo
---@field pending review.local.Comment[]
---@field submitted review.local.Comment[]
---@field next_id integer
---@field mtime? integer of the file when it was read
local Store = {}
Store.__index = Store

---@type table<string, review.local.Store> by git dir
local stores = {}

---@param repo review.Repo
local function file_of(repo)
  return repo.git_dir .. "/review/pending.json"
end

---@param file string
local function mtime(file)
  local stat = vim.uv.fs_stat(file)
  return stat and stat.mtime.sec * 1e9 + stat.mtime.nsec or nil
end

-- The comments of the repository. The file is read again only after it changed.
---@param repo review.Repo
---@return review.local.Store
function Store.of(repo)
  local file = file_of(repo)
  local time = mtime(file)
  local store = stores[repo.git_dir]
  if store and store.mtime == time then
    return store
  end
  store = setmetatable({ repo = repo, pending = {}, submitted = {}, next_id = 1, mtime = time }, Store)
  if time then
    local ok, json = pcall(vim.json.decode, table.concat(vim.fn.readfile(file), "\n"))
    if ok and type(json) == "table" then
      store.pending, store.submitted, store.next_id = json.pending or {}, json.submitted or {}, json.next_id or 1
    else
      vim.notify("Review: can't read " .. file, vim.log.levels.ERROR)
    end
  end
  stores[repo.git_dir] = store
  return store
end

-- Forgets what was read, so the next Store.of reads the files again
function Store.forget()
  stores = {}
end

-- Writes to a new file, then renames it: a crash leaves the old file
function Store:save()
  local file = file_of(self.repo)
  vim.fn.mkdir(vim.fs.dirname(file), "p")
  local json = { pending = self.pending, submitted = self.submitted, next_id = self.next_id }
  vim.fn.writefile({ vim.json.encode(json) }, file .. ".tmp")
  assert(vim.uv.fs_rename(file .. ".tmp", file))
  self.mtime = mtime(file)
end

-- Adds a pending comment and gives it an id
---@param c review.local.Comment
function Store:add(c)
  c.id, self.next_id = self.next_id, self.next_id + 1
  table.insert(self.pending, c)
  self:save()
end

-- Changes the comment with the id, then saves
---@param id integer
---@param change fun(list: review.local.Comment[], i: integer)
function Store:update(id, change)
  for _, list in ipairs({ self.pending, self.submitted }) do
    for i, c in ipairs(list) do
      if c.id == id then
        change(list, i)
        self:save()
        return
      end
    end
  end
end

-- Where the comment's text is in lines: at its line, or at the only place
-- within MOVE lines that has the same text. Outdated when there is none.
---@param c review.local.Comment
---@param lines? string[] nil when the file can't change
---@return integer line, integer end_line, boolean outdated
local function anchor(c, lines)
  if not lines then
    return c.line, c.end_line, false
  end
  local n = #c.text
  local function matches(at)
    for i = 1, n do
      if lines[at + i - 1] ~= c.text[i] then
        return false
      end
    end
    return true
  end
  if matches(c.line) then
    return c.line, c.end_line, false
  end
  local found
  for at = math.max(1, c.line - MOVE), math.min(#lines - n + 1, c.line + MOVE) do
    if matches(at) then
      if found then
        return c.line, c.end_line, true
      end
      found = at
    end
  end
  if found then
    return found, found + n - 1, false
  end
  return c.line, c.end_line, true
end

-- The comments that pass the filter (all without one), at the lines where
-- their text is now. lines_of gives the lines of a file that can change.
-- A comment that moved is saved at its new line.
---@param lines_of fun(a: review.Anchor): string[]?
---@param filter? fun(c: review.local.Comment): boolean
---@return review.local.Placed[]
function Store:place(lines_of, filter)
  local cache, moved, out = {}, false, {}
  for _, list in ipairs({ self.pending, self.submitted }) do
    for _, c in ipairs(list) do
      if not filter or filter(c) then
        local key = c.rev .. "\0" .. c.path
        if cache[key] == nil then
          cache[key] = Repo.changes(c.rev) and lines_of(c) or false
        end
        local line, end_line, outdated = anchor(c, cache[key] or nil)
        if line ~= c.line then
          c.line, c.end_line, moved = line, end_line, true
        end
        table.insert(out, { comment = c, outdated = outdated, pending = list == self.pending })
      end
    end
  end
  if moved then
    self:save()
  end
  return out
end

return Store
