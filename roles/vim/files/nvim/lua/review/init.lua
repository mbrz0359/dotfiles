-- One review flow for every change: a GitHub PR or an agent's work. The
-- <leader>r keys, signs and floats are the same; the backend keeps the
-- comments and sends them.
-- - github.lua: nvim opened by review-pr (zsh), with the PR in $REVIEW_PR.
--   Comments go into your pending GitHub review.
-- - local.lua: everything else. Comments stay on this machine until
--   <leader>rp sends them to the Claude terminal as one prompt.
local M = {}

-- What a backend does. A key whose function the backend doesn't have shows
-- the key's `missing` message.
---@class review.Backend
---@field comment fun()
---@field edit fun()
---@field delete fun()
---@field show_thread fun()
---@field pick fun()
---@field finish fun()
---@field open_view fun()
---@field toggle_mode fun()
---@field refresh fun()
---@field since_last? fun()
---@field on_diff_buf fun(buf: integer, ctx: {symbol: string})
---@field on_view_opened? fun()
---@field setup? fun()

---@return review.Backend
local function backend()
  local github = require("review.github")
  return github.pr() and github or require("review.local")
end

-- For diffview.lua's diff_buf_win_enter hook. An error here must not stop
-- the hook, which also sets up the diff pane: it becomes a warning.
---@param buf integer
---@param ctx {symbol: string}
function M.on_diff_buf(buf, ctx)
  local ok, err = pcall(backend().on_diff_buf, buf, ctx)
  if not ok then
    vim.notify("Review comments: " .. tostring(err), vim.log.levels.WARN)
  end
end

-- For diffview.lua's view_opened hook
function M.on_view_opened()
  local fn = backend().on_view_opened
  if fn then
    fn()
  end
end

---@class review.Key
---@field key string after <leader>r
---@field fn string the backend's function
---@field desc string
---@field mode? string|string[]
---@field missing? string

---@type review.Key[]
local keys = {
  { key = "c", fn = "comment", desc = "comment", mode = { "n", "x" } },
  { key = "e", fn = "edit", desc = "edit pending comment" },
  { key = "d", fn = "delete", desc = "delete pending comment" },
  { key = "t", fn = "show_thread", desc = "show comments on line" },
  { key = "a", fn = "pick", desc = "all comments" },
  { key = "p", fn = "finish", desc = "finish (submit)" },
  { key = "v", fn = "open_view", desc = "combined view" },
  { key = "m", fn = "toggle_mode", desc = "combined or commit by commit" },
  {
    key = "l",
    fn = "since_last",
    desc = "changes since last review",
    missing = "In a PR, review-pr offers the changes since your last review when it opens the PR",
  },
  { key = "r", fn = "refresh", desc = "refresh comments" },
}

-- The keys work in every buffer: in a local review you can also comment on
-- a file that you opened from the diff
function M.setup()
  for _, k in ipairs(keys) do
    vim.keymap.set(k.mode or "n", "<leader>r" .. k.key, function()
      local fn = backend()[k.fn]
      if fn then
        fn()
      else
        vim.notify(k.missing, vim.log.levels.INFO)
      end
    end, { desc = "Review: " .. k.desc })
  end
  local setup = backend().setup
  if setup then
    setup()
  end
end

return M
