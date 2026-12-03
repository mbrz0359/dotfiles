-- Show dotfiles such as .github in the pickers and the explorer. Snacks still
-- leaves out .git. zellij takes Alt+h, so the picker's toggle doesn't work.
return {
  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        sources = {
          files = { hidden = true },
          grep = { hidden = true },
          grep_word = { hidden = true },
          explorer = { hidden = true },
        },
      },
    },
  },
}
