# AGENTS.md

Ansible playbook for my machines. **This repository is public on GitHub.** Treat everything committed as published.

## Layout

- `local.yml`: one play per inventory group that has its own roles. `fedora` (parent of `desktop` and `work`) has the shared roles, then `desktop` adds its own, then `pi`, then `other` (non-Fedora hosts that get only a few roles). `work` has no play; add one when it needs a role the other Fedora hosts don't. Keep role lists alphabetical.
- `hosts`: inventory. `ayem` is the Raspberry Pi. Hostnames match inventory names.
- `group_vars/{all,fedora,desktop,work,pi}.yml`: variables, including inline vault-encrypted secrets.
- `host_vars/<host>.yml`: variables for one host, e.g. `apps_host_flatpaks` for apps that the rest of its group can't install.
- `backups/`: settings the playbook can't apply (see README.md). No role uses them.
- `roles/<name>/tasks/main.yml`: one role per app or tool. Group differences are data, not task files: a role keeps the common list in `defaults/` (e.g. `apps_flatpaks`) and an empty `<role>_group_<list>` that `group_vars/<group>.yml` fills. Files for one group or host are named after it (`files/zsh/<group|host>/`, `cli-tools-<group>.toml`), and a loop over `config_layers` (`group_vars/all.yml`) copies the ones that exist.

## Running

The agent's shell is bash and doesn't load the zsh config, so set the vault password source first:

```sh
export ANSIBLE_VAULT_IDENTITY_LIST="default@$PWD/vault-keyring-client.sh"
```

- ayem (over SSH, passwordless sudo): `ansible-playbook local.yml -l ayem [--check]`. Do a `--check` run for changes to the `pi` play.
- dumac, yagrum (over SSH, as the vaulted `ansible_user`): `ansible-playbook local.yml -l <host> -K` needs that host's sudo password. Ask me to run it in my own terminal.
- Local desktop: `ansible-playbook local.yml -l maciej-pc -K` needs my sudo password (`hosts` sets a local connection for it). Ask me to run it in my own terminal; `!` can't read the password.
- Checks: CI (`.github/workflows/ci.yml`) runs ansible-lint, markdownlint-cli2, the hook tests and the Renovate config validator. `.githooks/pre-commit` runs all but the Renovate validator before each commit, plus StyLua and lua-language-server on Lua and lints of the staged encrypted files, which CI can't read. Its comments say what runs when. Run ansible-lint with `ANSIBLE_VAULT_IDENTITY_LIST` unset, as CI and the hook do: with the password, the parallel syntax checks query the keyring and fail at random.
- Install tools only through the playbook: add the tool to the right `cli-tools-<group>.toml`, then ask me to run the playbook, and test the tool after that run. It is not on `PATH` before then: its mise shim refuses to run.
- Test tasks that need no `become` without my sudo password: copy them into a scratch role, with `dest` in the scratchpad and `debug` handlers of the same names, and run that role on `localhost` with `-c local`.

## nvim

The `vim` role copies `roles/vim/files/nvim` to `~/.config/nvim` on each run: change the repository's copy.

- Test changes with `roles/vim/tests/nvim-headless` (see its header).
- Read a plugin's source and `doc/` in `~/.local/share/nvim/lazy/<plugin>`, not on the web. To read a plugin that is not in the config yet, add its spec and run `nvim-headless`, which installs it.
- Turn on LazyVim extras in `lua/config/lazy.lua`. `:LazyExtras` writes `lazyvim.json`, which stays on one host.
- Update plugins only on the desktop, with `roles/vim/update-plugins` (see its header). The other hosts restore the repository's lock file. Renovate does not update it.
- Add spelling words to the encrypted `spell/en.utf-8.add`. `zg` keeps a word on one host only.

## Secrets

- Secrets are inline `!vault` values in `group_vars`, or whole encrypted files under `roles/*/files/`. LAN IP addresses count as secrets (see `lan_hosts`).
- Encrypt any file that names my employer or its products. Lists of public tools, like `cli-tools-work.toml`, stay plaintext. Commit messages and comments for an encrypted file describe the change generically ("Update a work Claude skill"), not its content. Give each encrypted file a `vault=<generic-name>` line in `.gitattributes` (`-` for spaces). A commit of only encrypted files has the message `Add|Update|Remove <generic name>`. Cover a change to these hook checks with a test in `.githooks/tests` (bats).
- The hooks reject words from my denylist (`.githooks/denied-words`) in staged files and commit messages. When they do, remove the word: name the change after the generic tool or language.
- To find an encrypted file, search its path (`git ls-files | grep <name>`): `git grep` can't see inside it.
- To read or change an encrypted file: `ansible-vault decrypt --output <scratch file> <file>`. To change it, edit that copy and `ansible-vault encrypt --output <file> <scratch file>`. Delete the scratch file after.
- Files for `work` hosts (Claude rules, skills) give an agent there only what it needs: not this repository's name or how I apply the playbook.
- Network exposure is private too: which services the tunnel or the internet can reach, and how. Comments and commit messages give reasons in generic terms ("the image gets security rebuilds").
- How I work at my job is private too: team habits, PR statistics, review practices. What I tell you about them is context for you. Comments, docs and commit messages give the generic reason ("an author can force-push").
- Never print decrypted values. Don't run `--diff` over tasks that template secrets (docker `env`/`command`, `/etc/unit-status.env`). Verify with `length` or `hash('sha256')` instead.
- To encrypt a value I give you, pipe it into `ansible-vault encrypt_string --stdin-name <var>` without echoing it. When I encrypt one myself, suggest `wl-paste -n | ansible-vault encrypt_string --stdin-name <var>` and check the result has no trailing newline.

## ayem

- `ansible-pull` applies `main` from GitHub nightly at 04:00. Changes deployed to ayem from a local checkout are reverted that night unless they're pushed.
- Pi-hole provides LAN DNS. Recreating its container or rebooting ayem (the `raspberry-pi` role reboots on cmdline changes) briefly takes DNS down.
- Collections come from Galaxy (`ansible-pull.service` installs the versions pinned in `requirements.yml`), not Debian.

## Conventions

- Follow [CODE_STYLE.md](CODE_STYLE.md) for formatting.
- Containers: `community.docker.docker_container`, `become: true`, data under `{{ ansible_docker_dir }}/<app>`, `restart_policy: unless-stopped`. Set `PUID`/`PGID` `1000` and `TZ: "{{ timezone }}"` only for images that use them.
- Pin image tags (not `latest`) so Renovate can update them. Renovate automerges minor/patch updates; majors get a PR.
- systemd services I should hear about when they fail get `OnFailure=unit-status@%n.service` (notifies Home Assistant).

## Git

- Ask before committing. Commits go to `main`.
- Imperative subject line. Add a short body explaining why when the subject doesn't make it obvious.
