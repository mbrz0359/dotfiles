-- Not in the init of the spec: lazy.nvim keeps only one init of a plugin, and
-- jinja.lua sets the nvim-treesitter one
vim.filetype.add({ extension = { omwfx = "glsl" } })

return {
  { "nvim-treesitter/nvim-treesitter", opts = { ensure_installed = { "glsl" } } },
}
