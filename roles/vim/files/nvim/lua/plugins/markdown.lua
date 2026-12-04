-- markdownlint-cli2 comes from mise (cli-tools-common.toml), so nvim and the
-- command line use one version: keep lang.markdown from installing Mason's.
return {
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(function(name)
        return name ~= "markdownlint-cli2"
      end, opts.ensure_installed or {})
    end,
  },
}
