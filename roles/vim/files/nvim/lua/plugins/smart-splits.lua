-- Alt h/j/k/l move between nvim splits and, at the edge, between zellij panes.
-- zellij sends these keys to vim-zellij-navigator, which passes them on only
-- when the pane runs nvim. The mappings are in config/keymaps.lua.
return {
  {
    "smart-splits-nvim/smart-splits.nvim",
    version = "^3.0.0",
    dependencies = { "smart-splits-nvim/backend-zellij-lua" },
    opts = {
      -- Outside zellij, use plain nvim window movement without a warning.
      mux = { backend = "smart-splits-backend-zellij-lua", warn_if_unusable = false },
      -- At the last split, run zellij move-focus(-or-tab), like zellij's own
      -- Alt h/j/k/l. The default, wrap, jumps to the split or pane on the
      -- other side.
      move = { at_edge = "stop" },
    },
  },
  {
    "smart-splits-nvim/backend-zellij-lua",
    main = "smart-splits-backend-zellij-lua",
    -- At the left or right edge, go to the next tab, like zellij's Alt h/l.
    opts = { move_cursor = { pane_or_tab = true } },
  },
}
