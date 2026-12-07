-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua

-- Replace the word under the cursor with the last yank. Replaces flash.nvim's S.
vim.keymap.set("n", "S", 'diw"0P', { desc = "Replace Word with Yank" })

vim.keymap.set({ "n", "x" }, "Y", '"+y', { desc = "Yank to Clipboard" })

-- Alt h/j/k/l move across nvim splits and zellij panes (lua/plugins/smart-splits.lua).
-- They replace LazyVim's Alt j/k line move, set before this file loads.
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  vim.keymap.set({ "n", "i", "x", "t" }, "<A-" .. key .. ">", function()
    require("smart-splits")["move_cursor_" .. dir]()
  end, { desc = "Go to " .. dir .. " Split or Pane" })
end

-- Like <leader>bd: keeps the window open
vim.keymap.set("n", "<A-w>", function()
  Snacks.bufdelete()
end, { desc = "Delete Buffer" })

vim.keymap.set("n", "<leader>cv", function()
  require("config.vault").show_value()
end, { desc = "Show Vault Value" })
