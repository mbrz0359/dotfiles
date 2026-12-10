-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Claude Code sets the terminal title with OSC 0 or 2. In a zellij pane, zellij
-- names the tab from it. In an nvim terminal, nvim keeps it in b:term_title and
-- does not pass it on: show the latest one in nvim's own title, also while a file
-- buffer has the cursor. Until a terminal sets a title, nvim shows its default.
if vim.env.ZELLIJ then
  vim.opt.title = true
  vim.api.nvim_create_autocmd("TermRequest", {
    group = vim.api.nvim_create_augroup("term_title", { clear = true }),
    callback = function(ev)
      if ev.data.sequence:find("^\27%][02];") then
        vim.g.term_title = vim.b[ev.buf].term_title
        -- Setting the option, even to the same value, makes nvim send the title
        vim.opt.titlestring = "%{g:term_title}"
      end
    end,
  })
end
