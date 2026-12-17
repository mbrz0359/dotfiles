-- No diagnostics in Markdown: there, most are style warnings from markdownlint.
-- In init, so that the autocmd also catches a file opened at startup.
return {
  {
    "neovim/nvim-lspconfig",
    init = function()
      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("markdown_no_diagnostics", { clear = true }),
        pattern = "markdown",
        callback = function(ev)
          vim.diagnostic.enable(false, { bufnr = ev.buf })
        end,
      })
    end,
  },
}
