-- Diffview for the review: the view of this tab, its files, and going to a
-- line in it
local M = {}

local classes = {
  diff = { "diffview.scene.views.diff.diff_view", "DiffView" },
  history = { "diffview.scene.views.file_history.file_history_view", "FileHistoryView" },
}

-- The Diffview view of this tab, or nil. With kind, only a view of that
-- kind: "diff" (DiffviewOpen) or "history" (DiffviewFileHistory).
---@param kind? "diff"|"history"
---@return table?
function M.view(kind)
  -- Diffview loads on its commands: before one, no tab has a view
  if not package.loaded["diffview.lib"] then
    return
  end
  local view = require("diffview.lib").get_current_view()
  if view and kind then
    local class = classes[kind]
    return view:instanceof(require(class[1])[class[2]]) and view or nil
  end
  return view
end

-- Closes the view of this tab, if there is one
function M.close()
  if M.view() then
    vim.cmd("DiffviewClose")
  end
end

-- The top level of the repository of the view
---@param view table
---@return string
function M.toplevel(view)
  return view.adapter.ctx.toplevel
end

-- A Diffview vcs.File: the file in one pane
---@class review.DiffviewFile
---@field path string
---@field rev table Diffview Rev
---@field symbol? string "a" for the left pane, "b" for the right
---@field bufnr? integer

-- The files in the panes of the view, such as the old and new side
---@param view? table
---@return review.DiffviewFile[]
function M.files(view)
  local files = {}
  for _, w in ipairs(view and view.cur_layout and view.cur_layout.windows or {}) do
    if w.file then
      table.insert(files, w.file)
    end
  end
  return files
end

-- The file of the view in the buffer, or nil
---@param view? table
---@param buf integer
---@return review.DiffviewFile?
function M.file_in_buf(view, buf)
  for _, f in ipairs(M.files(view)) do
    if f.bufnr == buf then
      return f
    end
  end
end

-- Whether the diff view has the path in its file list
---@param view table DiffView
---@param path string
function M.has_path(view, path)
  for _, f in view.files:iter() do
    if f.path == path then
      return true
    end
  end
  return false
end

-- Waits until the view of this tab shows path, then puts the cursor on line
-- in the pane whose file matches. Diffview opens files async.
---@param path string
---@param line integer
---@param matches fun(file: review.DiffviewFile): boolean
function M.go_to(path, line, matches)
  local win
  vim.wait(3000, function()
    local view = M.view()
    if not (view and view.cur_entry and view.cur_entry.path == path) then
      return false
    end
    for _, w in ipairs(view.cur_layout.windows) do
      if w.file and w.file.bufnr and matches(w.file) and w.id and vim.api.nvim_win_is_valid(w.id) then
        win = w.id
        return true
      end
    end
    return false
  end, 20)
  if not win then
    vim.notify(("Could not show %s in Diffview"):format(path), vim.log.levels.WARN)
    return
  end
  vim.api.nvim_set_current_win(win)
  local count = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(win))
  vim.api.nvim_win_set_cursor(win, { math.min(math.max(line, 1), count), 0 })
  vim.cmd("normal! zz")
end

return M
