-- Install the missing treesitter parsers, update the outdated ones, and wait
-- until they are done. The queries of nvim-treesitter fail on older parsers.
-- The vim role and update-plugins run it after a change of the plugins. By hand:
--   mise exec -- nvim --headless "+luafile ~/.config/nvim/scripts/treesitter-update.lua"
-- LazyVim starts the same update when lazy.nvim changes nvim-treesitter, but
-- does not wait for it, and nvim aborts it when it quits.

local TIMEOUT_MS = 10 * 60 * 1000

local function main()
  local ts = require("nvim-treesitter")
  -- Loading the plugin makes LazyVim install the missing parsers in the
  -- background. The install here waits for those too.
  local wanted = LazyVim.opts("nvim-treesitter").ensure_installed or {}
  assert(ts.install(wanted, { summary = true }):wait(TIMEOUT_MS), "some parsers were not installed")
  assert(ts.update(nil, { summary = true }):wait(TIMEOUT_MS), "some parsers were not updated")
end

local ok, err = pcall(main)
if ok then
  vim.cmd("qall!")
else
  io.stderr:write("\ntreesitter-update: " .. tostring(err) .. "\n")
  vim.cmd("cquit 1")
end
