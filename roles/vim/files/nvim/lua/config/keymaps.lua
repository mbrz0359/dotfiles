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

-- Go to the last tab and back, e.g. between Diffview and Claude. It works in a
-- terminal too, where gt and <Esc> go to the program. Alt is on the left
-- pinky, so the key is under the right index finger, next to Alt h/j/k/l.
vim.keymap.set({ "n", "i", "x", "t" }, "<A-u>", function()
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
vim.keymap.set("n", "<leader>fy", copy_file(":p", "path"), { desc = "Copy File Path" })
vim.keymap.set("n", "<leader>fY", copy_file(":t", "name"), { desc = "Copy File Name" })

vim.keymap.set("n", "<leader>cv", function()
  require("config.vault").show_value()
end, { desc = "Show Vault Value" })
