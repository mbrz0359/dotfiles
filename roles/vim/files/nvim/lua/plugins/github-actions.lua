-- GitHub Actions workflows, on top of the yamlls schemas from lang.yaml:
-- gh_actions_ls completes ${{ }} expressions and the inputs of actions in
-- `uses:`, actionlint (mise) checks expressions, jobs and run: scripts.
-- Both only for .github/workflows/; action.yml gets the yamlls schema only.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        gh_actions_ls = {},
      },
    },
  },
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters_by_ft = {
        yaml = { "actionlint" },
      },
      linters = {
        actionlint = {
          condition = function(ctx)
            return ctx.filename:find("/%.github/workflows/") ~= nil
          end,
        },
      },
    },
  },
}
