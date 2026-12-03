-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- They already set the space leader, number, relativenumber and ignorecase.

vim.opt.scrolloff = 5

-- Copy to the system clipboard only with Y (see keymaps.lua), as in IdeaVim
vim.opt.clipboard = ""

-- ansible-vault edit opens the decrypted file from ~/.ansible/tmp. Keep no
-- copy of it on disk: no undo, swap or backup file, and no ShaDa, which
-- stores registers and history.
local function is_vault_tmp(path)
  return vim.fn.fnamemodify(path, ":p"):find("/%.ansible/tmp/ansible%-local%-") ~= nil
end
vim.g.ansible_vault_edit = vim.iter(vim.fn.argv()):any(is_vault_tmp)
if vim.g.ansible_vault_edit then
  vim.opt.undofile = false
  vim.opt.swapfile = false
  vim.opt.backup = false
  vim.opt.writebackup = false
  vim.opt.shadafile = "NONE"
end
