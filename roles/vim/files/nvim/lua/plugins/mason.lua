-- Tools that come from outside Mason, so that nvim and the command line use one
-- version: keep the LazyVim extras from installing Mason's.
local not_from_mason = {
  ["ansible-lint"] = true, -- Fedora's python3-ansible-lint (see ansible.lua)
  ["markdownlint-cli2"] = true, -- mise (cli-tools-common.toml)
}

return {
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(function(name)
        return not not_from_mason[name]
      end, opts.ensure_installed or {})
    end,
  },
}
