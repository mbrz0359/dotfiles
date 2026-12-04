-- terraform_validate needs the terraform binary, which only work hosts have
-- (cli-tools-work.toml). Without it, nvim-lint shows an error on each run.
return {
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters = {
        terraform_validate = {
          condition = function()
            return vim.fn.executable("terraform") == 1
          end,
        },
      },
    },
  },
}
