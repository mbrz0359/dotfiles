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
}
