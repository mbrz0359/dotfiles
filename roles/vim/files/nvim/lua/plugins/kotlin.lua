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
  -- Test keys in Kotlin files of Maven projects, as for Java: they run Maven
  -- in Overseer (kotlin_test.lua)
  {
    "stevearc/overseer.nvim",
    init = function()
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "kotlin",
        callback = function(args)
          if not vim.fs.root(args.buf, "pom.xml") then
            return
          end
          local function test(fn, ...)
            local fn_args = { ... }
            return function()
              require("kotlin_test")[fn](unpack(fn_args))
            end
          end
          require("which-key").add({
            mode = "n",
            buffer = args.buf,
            { "<leader>t", group = "test" },
            { "<leader>tt", test("run", false), desc = "Run All Test" },
            { "<leader>tr", test("run", true), desc = "Run Nearest Test" },
            { "<leader>tT", test("pick"), desc = "Run Test" },
            { "<leader>tl", test("run_last"), desc = "Run Last Test" },
            { "<leader>to", test("output"), desc = "Show Test Output" },
          })
        end,
      })
    end,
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
