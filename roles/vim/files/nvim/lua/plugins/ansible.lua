-- Lint Ansible files like .githooks/pre-commit and CI do: with Fedora's
-- ansible-lint (python3-ansible-lint), not Mason's, with --offline, and
-- without the vault password. With it, ansible-lint's parallel syntax checks
-- query the keyring and fail at random.
return {
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(function(name)
        return name ~= "ansible-lint"
      end, opts.ensure_installed or {})
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        ansiblels = {
          cmd = { "env", "-u", "ANSIBLE_VAULT_IDENTITY_LIST", "ansible-language-server", "--stdio" },
          settings = {
            ansible = {
              validation = {
                lint = { arguments = "--offline" },
              },
            },
          },
        },
      },
    },
  },
}
