-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua

-- Replace the word under the cursor with the last yank. Replaces flash.nvim's S.
vim.keymap.set("n", "S", 'diw"0P', { desc = "Replace Word with Yank" })

vim.keymap.set({ "n", "x" }, "Y", '"+y', { desc = "Yank to Clipboard" })

vim.keymap.set("n", "<leader>cv", function()
  require("config.vault").show_value()
end, { desc = "Show Vault Value" })
