-- No signs in the sign column for warnings: they are often style warnings and
-- crowd the column. Underlines, virtual text and lists still show them.
return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      local severity = vim.diagnostic.severity
      opts.diagnostics.signs.severity = { severity.ERROR, severity.INFO, severity.HINT }
    end,
  },
}
