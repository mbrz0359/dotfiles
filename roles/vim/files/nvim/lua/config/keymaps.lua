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

-- Like <leader>bd: keeps the window open
vim.keymap.set("n", "<A-w>", function()
  Snacks.bufdelete()
end, { desc = "Delete Buffer" })

-- Copy Path and the file name, as in IntelliJ. The explorer has the same keys
-- for the item under the cursor (lua/plugins/snacks.lua).
local function copy_file(modifier, what)
  return function()
    local value = vim.fn.expand("%" .. modifier)
    if value == "" then
      Snacks.notify.warn("The buffer has no file")
      return
    end
    vim.fn.setreg("+", value)
    Snacks.notify("Copied " .. what .. ": " .. value)
  end
end
vim.keymap.set("n", "<leader>fy", copy_file(":t", "name"), { desc = "Copy File Name" })
vim.keymap.set("n", "<leader>fY", copy_file(":p", "path"), { desc = "Copy File Path" })

vim.keymap.set("n", "<leader>cv", function()
  require("config.vault").show_value()
end, { desc = "Show Vault Value" })
