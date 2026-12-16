-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua

-- Claude Code sets the terminal title with OSC 0 or 2, and Ghostty names
-- the tab from it. In an nvim terminal, nvim keeps it in
-- b:term_title and does not pass it on: show the latest one in nvim's own title,
-- also while a file buffer has the cursor. Until a terminal sets a title, nvim
-- shows its default.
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

-- Highlight yanked text as IdeaVim's highlightedyank does: in its green (see
-- YankHighlight in colorscheme.lua) and for 300 ms. Replaces LazyVim's
-- autocmd, which uses IncSearch for 150 ms.
vim.api.nvim_create_autocmd("TextYankPost", {
  group = vim.api.nvim_create_augroup("lazyvim_highlight_yank", { clear = true }),
  callback = function()
    local opts = { higroup = "YankHighlight", timeout = 300 }
    if vim.fn.has("nvim-0.13") == 1 then
      vim.hl.hl_op(opts)
    else
      ---@diagnostic disable-next-line: deprecated
      vim.hl.on_yank(opts)
    end
  end,
})
