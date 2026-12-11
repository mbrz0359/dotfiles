-- Ansible templates (*.j2, see options.lua). No LazyVim extra covers Jinja:
-- highlight it with the treesitter parsers.
return {
  { "nvim-treesitter/nvim-treesitter", opts = { ensure_installed = { "jinja", "jinja_inline" } } },
}
