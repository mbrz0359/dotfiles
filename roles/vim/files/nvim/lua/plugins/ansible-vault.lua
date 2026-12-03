-- See options.lua. Don't save a session for an ansible-vault edit: it would
-- replace the session of the current directory with a file that is gone.
return {
  { "folke/persistence.nvim", cond = not vim.g.ansible_vault_edit },
}
