-- Lint Ansible files like .githooks/pre-commit and CI do: with Fedora's
-- ansible-lint (python3-ansible-lint), not Mason's, with --offline, and
-- without the vault password. With it, ansible-lint's parallel syntax checks
-- query the keyring and fail at random.
return {
  {
    -- nvim-ansible finds roles, group_vars and playbook*.yml, but not other
    -- playbooks in the project root, such as local.yml: treat YAML files next
    -- to ansible.cfg as Ansible too
    "mfussenegger/nvim-ansible",
    init = function()
      vim.filetype.add({
        pattern = {
          [".*%.ya?ml"] = function(path)
            if vim.uv.fs_stat(vim.fs.joinpath(vim.fs.dirname(path), "ansible.cfg")) then
              return "yaml.ansible"
            end
          end,
        },
      })
    end,
  },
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
