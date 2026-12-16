-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- They already set the space leader, number, relativenumber and ignorecase.

vim.opt.scrolloff = 5

-- While typing a search, highlight only the current match, and clear it on
-- Enter, as in IdeaVim
vim.opt.hlsearch = false

-- In a changed line, highlight the changed words, as delta does, not single
-- characters
vim.opt.diffopt:remove("inline:char")
vim.opt.diffopt:append("inline:word")

-- The login shell, and so $SHELL, is bash. Open zsh in terminals
-- (<leader>ft), as Ghostty's command does.
vim.opt.shell = "zsh"

-- Copy to the system clipboard only with Y (see keymaps.lua), as in IdeaVim
vim.opt.clipboard = ""

-- Don't format on save. Format with <leader>cf, or turn it back on with
-- <leader>uf (this buffer) or <leader>uF (all buffers).
vim.g.autoformat = false

-- prettier also takes YAML and Markdown: use it only in projects that have a
-- prettier config, not on Ansible files
vim.g.lazyvim_prettier_needs_config = true

-- zg adds a word to this host's list, which the playbook leaves alone. 2zg
-- adds it to the shared list from the repo, which the next playbook run
-- overwrites: add the word to the repo's encrypted list to keep it.
vim.opt.spellfile = {
  vim.fn.stdpath("config") .. "/spell/local.utf-8.add",
  vim.fn.stdpath("config") .. "/spell/en.utf-8.add",
}

vim.filetype.add({
  extension = {
    -- Ansible templates. nvim maps only *.jinja to jinja.
    j2 = "jinja",
    omwfx = "glsl",
  },
  pattern = {
    -- nvim-ansible finds roles, group_vars and playbook*.yml, but not other
    -- playbooks in the project root, such as local.yml: treat YAML files next
    -- to ansible.cfg as Ansible too
    [".*%.ya?ml"] = function(path)
      if vim.uv.fs_stat(vim.fs.joinpath(vim.fs.dirname(path), "ansible.cfg")) then
        return "yaml.ansible"
      end
    end,
  },
})

-- Decrypt vault files on open (see vault.lua). Here, not in autocmds.lua,
-- which loads after the files given on the command line.
require("config.vault")
