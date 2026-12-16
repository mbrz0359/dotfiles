-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua

-- Replace the word under the cursor with the last yank. Replaces flash.nvim's S.
vim.keymap.set("n", "S", 'diw"0P', { desc = "Replace Word with Yank" })

vim.keymap.set({ "n", "x" }, "Y", '"+y', { desc = "Yank to Clipboard" })

-- Go to the last tab and back, e.g. between Diffview and Claude. It works in a
-- terminal too, where gt and <Esc> go to the program. Ctrl-; is next to the
-- Ctrl-h/j/k/l window keys. The terminal must send it with the kitty keyboard
-- protocol, as Ghostty does.
vim.keymap.set({ "n", "i", "x", "t" }, "<C-;>", function()
  if vim.fn.tabpagenr("#") > 0 then
    vim.cmd("tabnext #")
  end
end, { desc = "Go to Last Tab" })

-- Copy the file name or path, as the explorer does for its item (clipboard.lua)
for lhs, name_only in pairs({ ["<leader>fy"] = true, ["<leader>fY"] = false }) do
  vim.keymap.set("n", lhs, function()
    require("clipboard").copy_path(vim.fn.expand("%:p"), name_only)
  end, { desc = name_only and "Copy File Name" or "Copy File Path" })
end

vim.keymap.set("n", "<leader>cv", function()
  require("config.vault").show_value()
end, { desc = "Show Vault Value" })

-- The <leader>r review keys, for GitHub PRs and agent changes (review/)
require("review").setup()
