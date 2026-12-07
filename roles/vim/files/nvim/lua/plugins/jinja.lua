-- Ansible templates (*.j2). nvim maps only *.jinja to the jinja filetype.
-- No LazyVim extra covers Jinja: highlight it with the treesitter parsers.
return {
  {
    "nvim-treesitter/nvim-treesitter",
    init = function()
      vim.filetype.add({ extension = { j2 = "jinja" } })
    end,
    opts = { ensure_installed = { "jinja", "jinja_inline" } },
  },
}
