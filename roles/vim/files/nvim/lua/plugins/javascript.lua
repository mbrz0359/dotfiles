-- oxlint for JavaScript and TypeScript, as a language server. The binary
-- comes from mise, not Mason, so that nvim and the project use one version.
-- A project's own node_modules/.bin/oxlint comes first.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        oxlint = {
          mason = false,
        },
      },
    },
  },
}
