-- Plugins from the old init.vim that LazyVim doesn't have. LazyVim already
-- has commenting (gc, built into Neovim) and yank highlighting.
return {
  -- ys, cs and ds, as in vim-surround
  { "kylechui/nvim-surround", event = "VeryLazy", opts = {} },

  -- cx to exchange two text objects
  { "tommcdo/vim-exchange", event = "VeryLazy" },

  -- Parsers for justfiles and the zellij config (replaces vim-just)
  { "nvim-treesitter/nvim-treesitter", opts = { ensure_installed = { "just", "kdl" } } },
}
