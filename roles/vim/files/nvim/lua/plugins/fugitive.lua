-- For :Git commit from Diffview's file panel (diffview.lua): the message opens
-- in a split, as with git's editor. Diffview refreshes on fugitive's
-- FugitiveChanged event.
return {
  { "tpope/vim-fugitive", cmd = { "Git", "G" } },
}
