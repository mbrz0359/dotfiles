-- No diagnostics as virtual text at the end of lines in Markdown: there, most
-- are style warnings from markdownlint. Signs and underlines stay.
return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      local virtual_text = opts.diagnostics.virtual_text
      opts.diagnostics.virtual_text = function(_, bufnr)
        return vim.bo[bufnr].filetype ~= "markdown" and virtual_text
      end
    end,
  },
}
