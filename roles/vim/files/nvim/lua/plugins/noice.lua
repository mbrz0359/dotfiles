-- Show short messages and LSP progress at the bottom left: at the bottom right
-- they cover the Claude pane on the right side
return {
  {
    "folke/noice.nvim",
    opts = {
      views = {
        mini = {
          position = { col = 0 },
          align = "message-left",
        },
      },
    },
  },
}
