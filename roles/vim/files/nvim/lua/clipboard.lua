-- Copy Path and the file name, as in IntelliJ: Space f Y and Space f y, in a
-- buffer (config/keymaps.lua) and in the explorer (plugins/snacks.lua).
local M = {}

---@param path string? the full path, nil or "" when there is no file
---@param name_only boolean copy only the file name
function M.copy_path(path, name_only)
  if not path or path == "" then
    Snacks.notify.warn("No file to copy")
    return
  end
  local value = name_only and vim.fs.basename(path) or path
  vim.fn.setreg("+", value)
  Snacks.notify("Copied " .. (name_only and "name" or "path") .. ": " .. value)
end

return M
