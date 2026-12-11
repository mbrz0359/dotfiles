# dotfiles

Ansible playbook (`local.yml`) for my machines.

## Ansible Vault password

The vault password is stored in GNOME Keyring and read by [`vault-keyring-client.sh`](vault-keyring-client.sh). The `zsh` role sets `ANSIBLE_VAULT_IDENTITY_LIST` to use it, so no vault flags are needed.

### Setup

```sh
# Store the password (from KeePassXC); secret-tool prompts for it
secret-tool store --label='Ansible vault (default)' service ansible-vault vault-id default

# Install the collections pinned in requirements.yml (again when they change)
ansible-galaxy collection install -r requirements.yml

# First run, before the zsh config is deployed
ansible-playbook --vault-id default@./vault-keyring-client.sh local.yml -K

# Verify decryption (prints true)
ansible ayem -m debug -a 'msg={{ cloudflared_token | length > 0 }}'
```

### ansible-pull hosts

The `ansible-pull` role installs a daily systemd timer that applies `main` locally. The vault password is stored with `systemd-creds` in `/etc/credstore.encrypted/ansible-vault`. It is encrypted on the first run from a machine with the keyring entry. To replace it (e.g. after rotating the password), delete that file and run the playbook again.

```sh
systemctl list-timers ansible-pull.timer
journalctl -u ansible-pull.service
```

To add another vault ID, store it with `vault-id <id>` and append `,<id>@$HOME/Workspace/dotfiles/vault-keyring-client.sh` to `ANSIBLE_VAULT_IDENTITY_LIST`.

## Backups

[`backups/`](backups) holds settings the playbook can't apply, kept so they can be restored by hand:

- `vimium-options.json`: Vimium options in LibreWolf (Flatpak). Restore it from the Backup and Restore section of Vimium's options page.

## Checks

CI runs `ansible-lint --offline` (it includes the syntax check), markdownlint-cli2, the bats tests of the hooks and the Renovate config validator in a Fedora container, with the `ansible-core` and `python3-ansible-lint` packages the `cli-tools` role installs on desktops. The pre-commit hook in [`.githooks/`](.githooks) runs the same checks before each commit, except the Renovate validator. It runs the hook tests only when the hooks change, and ansible-lint only when YAML files or the ansible-lint config are staged; for a full lint, run `ansible-lint --offline`. The hook also checks Lua with StyLua and lua-language-server, and lints the staged encrypted files, which CI can't decrypt. Enable the hook once per clone:

```sh
git config core.hooksPath .githooks
```

The hooks also check that exactly the files that [`.gitattributes`](.gitattributes) marks with `vault` are staged encrypted, and reject staged changes, file names and commit messages that contain a word from `~/.config/dotfiles/denylist`. The list stays outside the repository: put one word or phrase on each line.
