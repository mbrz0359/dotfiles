# Plan: move from IntelliJ to Neovim

Most work now happens in the terminal (k9s, Claude Code, zellij). IntelliJ is
used mainly to review code and run JUnit tests, in Java projects and in Helm
chart projects that use JavaScript in Helm hooks. This plan replaces those uses
with Neovim.

## What replaces each IntelliJ use in Java projects

| Need | Neovim option | Gap compared to IntelliJ |
| --- | --- | --- |
| Go to definition, usages, implementations, call hierarchy | `nvim-jdtls` (Eclipse JDT language server) | Less precise and slower on large multi-module projects. Lombok needs the `-javaagent` flag. The first project import is slow. |
| Code review | `diffview.nvim` (`diffview-plus.nvim` fork; branch diff, file history) is the review tool, with `gitsigns.nvim` and `octo.nvim` (GitHub PR comments). Outside nvim: `delta` as git pager, `lazygit` for git work (staging, rebase, branches), not for review. | Small. `review-pr` checks out the PR and opens its commits in Diffview. |
| Run JUnit tests | `neotest` + `neotest-java`, or a mapping that runs `mvn -Dtest=Class#method test` in a zellij pane | Weaker test-tree UI. Small when Claude runs the tests. |
| Debug a test | `nvim-dap` + `java-debug` (through jdtls) | Works but is clumsy. Biggest gap. |
| Refactor | jdtls code actions (rename, extract, organize imports) | Fewer refactorings, less safe on large changes. Claude covers much of this. |

## What replaces each IntelliJ use in Helm chart projects

| Need | Neovim option | Gap compared to IntelliJ |
| --- | --- | --- |
| Edit templates (`templates/*.yaml`, `_helpers.tpl`) | `helm-ls` (Helm language server) with the `helm` filetype. It runs `yaml-language-server` inside the YAML parts. | Small. helm-ls completes `.Values`, goes to the definition in `values.yaml`, and shows hover docs for template functions. IntelliJ resolves `include` and `define` across files slightly better. |
| `values.yaml`, `Chart.yaml` and Kubernetes schemas | `yaml-language-server` with SchemaStore (`b0o/SchemaStore.nvim`). `values.schema.json` gives completion in `values.yaml`. | Small. Rendered Kubernetes manifests need a schema modeline or a `yamlls` setting per glob. |
| JavaScript files used by hooks | `vtsls` (TypeScript language server, also for plain JS), the `oxlint` language server from nvim-lspconfig, `prettier` through `conform.nvim` | Small. Add a `jsconfig.json` (and `// @ts-check` if wanted) so the server knows the Node version and types. Use the `oxlint` binary from mise, not from Mason, so the editor and the project use the same version. |
| Run JS tests | `neotest` + `neotest-jest` or `neotest-vitest`, or `node --test` in a zellij pane | Small. |
| Debug JS | `nvim-dap` + `js-debug-adapter` (vscode-js-debug) | Works, more set-up than IntelliJ. |
| Check rendered output | `helm template`, `helm lint`, `ct lint` (chart-testing), `kubeconform` in a zellij pane or as a mapping. `helm-unittest` plugin for template tests. | None: IntelliJ uses the same CLIs. |

The hook scripts are separate `.js` files, so they get full LSP support.

## Steps

1. **Config**: Done: `files/nvim/` is a [LazyVim](https://www.lazyvim.org/)
   config with the old `init.vim` settings and mappings, `nvim-surround`,
   `vim-exchange`, and the `just` and `kdl` parsers in place of `vim-just`.
   It turns off LazyVim's yank to the system clipboard, so only `Y` does it.
   `lang.yaml`, `lang.helm`, `lang.json`, `lang.java`, `lang.kotlin`,
   `lang.typescript`, `formatting.prettier`, `lang.ansible`, `lang.markdown`,
   `lang.toml`, `lang.docker` and `lang.terraform` are on. GitHub Actions workflows get `gh_actions_ls` (expression and action
   input completion) and `actionlint` through nvim-lint
   (`lua/plugins/github-actions.lua`). Kotlin uses JetBrains' `kotlin-lsp`
   from mise, not fwcd's `kotlin-language-server` that the extra sets up
   (`lua/plugins/kotlin.lua`). JavaScript gets the nvim-lspconfig `oxlint`
   server with oxlint from mise (`lua/plugins/javascript.lua`). Prettier
   formats only in projects with a prettier config
   (`lazyvim_prettier_needs_config` in `options.lua`), so it leaves this
   repo's YAML and Markdown alone. Ansible files are linted like in
   `.githooks/pre-commit`: Fedora's ansible-lint, `--offline`, no vault
   password; YAML files next to `ansible.cfg` (`local.yml`) count as Ansible
   (`lua/plugins/ansible.lua`). markdownlint-cli2 comes from mise, not Mason
   (`lua/plugins/markdown.lua`). `terraform validate` runs only where
   `terraform` is installed (`lua/plugins/terraform.lua`). `satellite.nvim`
   marks changed lines, diagnostics and search matches on a scrollbar, as
   IntelliJ does next to its scrollbar (`lua/plugins/satellite.lua`).
   `editor.overseer` runs commands as tasks (Run Anything): `Space o o`
   lists the recipes of the justfiles from the project up to `~`, and
   `Space o s` (`:OverseerShell`, `lua/plugins/overseer.lua`) runs any
   command. Finished tasks stay in the task list (`Space o w`) to run
   again. A recipe runs in its justfile's folder, so a `~/.justfile`
   suits only commands that don't depend on the project. There are no templates yet: Maven goals and the Helm commands
   (step 12) can become templates in the nvim config if they are useful.
   `test.core` and `dap.core` are on. In Java, jdtls runs JUnit tests
   with java-test and java-debug (Mason): `Space t t` runs the class,
   `Space t r` the nearest test, `Space t T` picks one. These mappings save
   all files and build with jdtls first: jdtls compiles into `target/` only
   on save, so a test with unsaved changes ran its old code
   (`lua/plugins/java.lua`). Tests run in the debugger, so breakpoints
   (`Space d b`) stop them. The debugger panels open only when a test
   stops, and close when it ends; `lua/plugins/dap.lua` keeps the size of
   the other windows, such as the explorer. Results: a notification
   with the counts (history: `Space s n`), `✓`/`✗` at the test methods, and
   the failures in Trouble, which a run with no failures closes. This is
   not neotest: the other `Space t` mappings (neotest) do nothing in Java
   files. neotest with `neotest-java` (test tree) was tried and dropped: it
   runs its own JUnit console jar, not the project's JUnit, and the JUnit 6
   jar needs Java 17, so JDK 11 projects fail.
   Still to do:
   - Kotlin tests and debugging. kotlin-lsp has no debugger or test runner,
     and the `lang.kotlin` dap configuration needs fwcd's
     `kotlin-debug-adapter`, which is not installed.
   - Turn on these editor extras that match IntelliJ features, one at a
     time, first the first two:
     - `util.octo`: review GitHub PRs and comment on them in nvim. The code
       review row above names `octo.nvim`, but it is not installed.
     - `editor.inc-rename`: shows the rename in every place while you type
       (`\r`, RenameElement).
     - `coding.yanky`: yank history picker (Clipboard history).
     - `util.rest`: `.http` request files with kulala.nvim (Ultimate's HTTP
       client). Only if the HTTP client is in use.
     - `util.project`: picker for recent projects (Open Recent Project).

     Not needed: `editor.mini-move` (uses `Alt h/j/k/l`, which zellij
     takes), `editor.illuminate` (Snacks already highlights other uses of the
     word under the cursor), `editor.refactoring` (jdtls code actions cover
     Java), `editor.outline` and `editor.aerial` (Structure view: tried, not
     liked, and not used in IntelliJ either). `editor.harpoon2`,
     `editor.dial` and `coding.neogen` only if missed.
2. **Dependencies**: Done: `ripgrep`, `fd` and `tree-sitter` are in
   `cli-tools-common.toml` (mise). `gcc`
   compiles tree-sitter parsers. jdtls 1.63 needs JDK 25: `zulu-25` is in
   `cli-tools-desktop.toml`, and on work hosts the JDKs are installed by
   hand with `mise use -g` (`zulu-25` is installed there too). Some projects
   still use JDK 17. Done in `lua/plugins/java.lua`:
   - Start jdtls with a fixed JDK 25 (`--java-executable`). Otherwise a
     project's mise config with JDK 17 starts jdtls on JDK 17, and it fails.
   - Register JDK 11, 17, 21 and 25 in `java.configuration.runtimes`, so
     that jdtls uses the JDK 17 class library for JDK 17 projects.
   - Find the paths at start-up with `mise where java@zulu-<version>`, not
     hard-coded.

   The JS
   language servers need Node (`node` is in `cli-tools-common.toml`). Mason
   installs jdtls, java-debug, helm-ls, yaml-language-server, vtsls, prettier
   and js-debug-adapter, or pin them in the role.
3. **Role clean-up**: Done: the role removes `init.vim`, `plugged/` and
   vim-plug, and the handler runs `Lazy! restore`.
4. **Config files and lock file**: Done: the role copies `files/nvim/`, with
   `lazy-lock.json` to pin plugins. ansible-pull on the work host has no
   checkout to edit, so the config is copied, not linked:
   - Try a change in `~/.config/nvim`. When it works, put it in the repo on
     the desktop, commit and push. The next playbook run (ansible-pull on the
     work host) overwrites the repo's files in `~/.config/nvim`, also
     `lazy-lock.json` after a plugin update.
   - Turn on extras in `lua/config/lazy.lua`, not with `:LazyExtras`.
     They must come before `lua/plugins/`, or LazyVim warns about the order. `:LazyExtras`
     writes `~/.config/nvim/lazyvim.json`, which is not in the repo, so its
     choices stay on that host only.
   - Update plugins only on the desktop: `:Lazy update`, then copy
     `~/.config/nvim/lazy-lock.json` into the repo and commit it. The handler
     runs `Lazy! restore` on the other hosts.
   - Renovate does not update `lazy-lock.json`.
   - Spelling: `zg` adds a word to `spell/local.utf-8.add`, which stays on
     that host. `2zg` adds it to the shared `spell/en.utf-8.add`. That file is
     encrypted in the repo, because it names work products: add the word
     with `ansible-vault edit` and commit it. The role's copy decrypts it,
     and the handler compiles it with `mkspell!`.
5. **IdeaVim**: Done: `files/ideavimrc` stands alone and no longer sources
   `init.vim`. The `has('ide')` block moved out of `init.vim`.
6. **Mappings**: Done: no custom mappings. LazyVim's default keys (and the
   `lang.java` extra's) do what the `ideavimrc` mappings do, for example `gI`
   for `gi`, `]e` for `ge`, `<leader>cgs` for `gs`, `<leader>cgS` for `gt`
   and `<leader>ghr` for `\z`. A printed cheat sheet lists them all while
   I learn them.
7. **zellij keys**: zellij starts in locked mode but keeps `Alt n`, `Alt f`,
   `Alt i/o`, `Alt [/]` and `Alt +/-/=`. Neovim never gets these keys.
   Done: `Alt h/j/k/l` and the Alt arrows move across Neovim splits and zellij panes alike.
   zellij sends them to the `vim-zellij-navigator` plugin, which passes them
   on when the pane runs `nvim` (`roles/zellij/files/config.kdl`).
   `smart-splits.nvim` moves between splits and, at the last split, runs
   `zellij action move-focus(-or-tab)` (`lua/plugins/smart-splits.lua`,
   mappings in `lua/config/keymaps.lua`). The first use on a host asks to
   grant the plugin permissions. Still to do:
   - LazyVim's `Alt j/k` line move is gone: map it to other keys if needed.
   - The Snacks picker toggles ignored files (`Alt i`) and symlinks
     (`Alt f`) with zellij keys. Hidden files are on by default; `Alt h`
     toggles them in the search field again, but not in the result list,
     where it moves to the left (`lua/plugins/snacks.lua`). The explorer
     has `H` and `I` for hidden and ignored files. Map the other toggles to
     other keys if needed.
8. **Secrets in undo files**: Done: `ansible-vault edit` opens the decrypted
   file from `~/.ansible/tmp/ansible-local-*/`. When Neovim starts with such
   a file, `options.lua` turns off `undofile`, `swapfile`, `backup`,
   `writebackup` and ShaDa, and `plugins/ansible-vault.lua` turns off
   persistence.nvim sessions. Tested with a real `ansible-vault edit`: no
   undo, swap, ShaDa or session file is written.
9. **`EDITOR`**: Done: `.zshrc` exports `EDITOR=nvim` and `VISUAL=nvim`.
   git, k9s (`e` on a resource), `ansible-vault edit`, Claude Code (`Ctrl+G`)
   and zellij scrollback use it.
10. **Code review tools**: Done. Diffview in nvim is the review tool:
    `diffview-plus.nvim` (maintained fork of `diffview.nvim`) is in the nvim
    config, on `Space g v`. Lines wrap, added and deleted files open in
    one window, and `g Ctrl+x` switches the panes between side by side and
    stacked. `review-pr` in `zsh/common/github.zsh` checks out
    a PR, fetches its base branch and opens `DiffviewFileHistory` on the PR's
    commits. For the whole PR as one diff: `:DiffviewOpen origin/<base>...HEAD`.
    `delta` is the git pager (`git` role). The `lazygit` role installs
    lazygit for git work, not for review, with `delta` as its diff renderer
    (`D` on a commit opens `git show` in delta); `Space g g` opens it in nvim.
11. **Claude Code**: Done: the `ai.claudecode` extra adds
    `coder/claudecode.nvim`. It gives Claude the selection, open files and
    LSP diagnostics, and shows Claude's edits as a diff in nvim (`Space a a`
    accepts, `Space a d` rejects). `lua/plugins/claudecode.lua` loads it at
    start-up, so Claude in a zellij pane connects with `/ide`.
12. **Helm tools**: Done in the `k8s-cli-tools` role: `kubeconform` (mise,
    work hosts) and the `helm-unittest` plugin (work hosts, version in
    `defaults/main.yml` for Renovate). Still to do: map `helm template`,
    `helm lint` and `helm unittest` for the current chart to leader keys.

No change needed: the JetBrains Mono Nerd Font (`fonts` role) has the icons
LazyVim uses. The `vim` role is only in the Fedora play, so ayem is not
affected.

Time: about a weekend to set up, then 2–4 weeks before review feels as fast as
in IntelliJ.

## Before cancelling IntelliJ Ultimate

Since 2025.3, JetBrains ships one IntelliJ IDEA download. Without a
subscription, the free core still has Java, JUnit, Maven/Gradle, git and the
debugger. Ultimate adds Spring, database tools, the HTTP client and the
profiler. Confirm the current split on the JetBrains site.

JavaScript/TypeScript support and the Kubernetes plugin (Helm support) have
been Ultimate-only. If that is still true, the free IntelliJ is no fallback for
Helm chart projects: Neovim must cover them before Ultimate is cancelled.

## Decision

- Use Neovim (LazyVim + jdtls + helm-ls + vtsls + diffview) for review and
  tests.
- Test the Helm and JS set-up on a real chart project before cancelling
  Ultimate.
- Cancel Ultimate unless its Spring, database or Kubernetes tools are needed.
- Keep the free IntelliJ for hard Java debugging sessions during the change.
