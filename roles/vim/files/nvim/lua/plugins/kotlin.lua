-- lang.kotlin uses fwcd's kotlin-language-server, which gets no releases.
-- Use JetBrains' kotlin-lsp (IntelliJ based) instead, from mise: Mason's
-- package does not install on arm64. mise names the binary kotlin-lsp.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        kotlin_language_server = { enabled = false },
        kotlin_lsp = {
          mason = false,
          cmd = { "kotlin-lsp", "--stdio" },
        },
      },
    },
  },
  -- No ktlint warnings: almost all of them are about formatting, which
  -- Space c f fixes. ktlint still formats (conform).
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = function(_, opts)
      opts.linters_by_ft.kotlin = nil
    end,
  },
}
