-- Shows the result of a Java or Kotlin test run: the counts in a notification
-- (kept in the history, Space s n) and the failures, which the runner put in
-- the quickfix list, in Trouble. A run with no failures closes Trouble.
local M = {}

---@param failed integer
---@param passed integer
---@param has_items boolean the quickfix list has failures with a location
function M.show(failed, passed, has_items)
  local trouble = require("trouble")
  if failed == 0 then
    vim.notify(("Tests: ✓ %d passed"):format(passed))
    trouble.close({ mode = "quickfix" })
    return
  end
  vim.notify(("Tests: ✗ %d failed, ✓ %d passed"):format(failed, passed), vim.log.levels.ERROR)
  if has_items then
    trouble.open({ mode = "quickfix", focus = false })
  end
end

return M
