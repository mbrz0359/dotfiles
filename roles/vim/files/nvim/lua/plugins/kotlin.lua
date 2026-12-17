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
          -- The root of a multi-module project, not the module of the file:
          -- the nearest pom.xml or build.gradle(.kts) only when there is none
          -- of the first group. These are the groups of lspconfig's jdtls.
          root_markers = {
            { "mvnw", "gradlew", "settings.gradle", "settings.gradle.kts", ".git" },
            { "pom.xml", "build.gradle", "build.gradle.kts", "workspace.json" },
          },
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
