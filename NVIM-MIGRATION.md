# Neovim migration: open items

The nvim config (`roles/vim/files/nvim`) replaces IntelliJ for code review and tests in Java and Helm chart projects. These items are still open. Delete this file when they are done.

## Config

- Kotlin tests and debugging. kotlin-lsp has no debugger or test runner, and the `lang.kotlin` dap configuration needs fwcd's `kotlin-debug-adapter`, which is not installed.
- Turn on these LazyVim extras one at a time, first `coding.yanky`:
  - `coding.yanky`: yank history picker (IntelliJ's clipboard history).
  - `util.rest`: `.http` request files with kulala.nvim (Ultimate's HTTP client). Only if the HTTP client is in use.
- Overseer has no templates yet: Maven goals can become templates if they are useful.

These extras were tried or considered and are not wanted:

- `editor.mini-move`: it uses `Alt h/j/k/l`, which move across splits and panes.
- `editor.illuminate`: Snacks already highlights the other uses of the word under the cursor.
- `editor.refactoring`: jdtls code actions cover Java.
- `editor.outline`, `editor.aerial` (Structure view): tried, not liked.
- `editor.harpoon2`: the buffer picker and recent files cover it.
- `coding.neogen`: Claude writes most doc comments.
- `util.octo`: Diffview is the one diff UI, and octo shows only GitHub PRs, not uncommitted changes or history.
- `util.project`: `Space f p` already opens the Snacks projects picker.

## PR review

Diffview is the one diff UI: PRs, AI changes and history. `review-pr` (zsh) opens a PR in it, and `lua/review.lua` adds comments to the pending GitHub review, the open threads and the `<leader>r` keys.

Check a change to the review workflow against these requirements:

- One tool per job: one diff UI for PRs, uncommitted AI changes and git history, with the same keys and look. No second tool for a job that one already does (octo.nvim and lazygit were turned down for this).
- Comment on a PR from the diff, as a pending GitHub review.
- Switch fast between the diff and the real file with the LSP.
- Side by side, with little noise, as in delta.
- Both the whole PR and commit by commit, one key apart.
- Show only the changes since the last review, also after a rebase or force-push.
- Open a review without a checkout, and with one in a worktree when the LSP is needed.
- Go from the git log (`Space g l`) to Diffview, also for a range of commits.

Open items:

- Test a full review on a real PR: comment, reply and submit in the Snacks PR buffer.
- Save `refs/reviewed/pr-<n>` when a review is submitted, not each time `review-pr` opens the PR.
- Commit without lazygit, which is too much for only commits. Then remove the `lazygit` role and `Space g g`.
- Profile the scrolling lag in Java files of large multi-module projects: jdtls on and off, then semantic tokens, inlay hints, code lens, satellite and treesitter.

## zellij keys

zellij keeps `Alt n`, `Alt f`, `Alt i/o`, `Alt [/]` and `Alt +/-/=` in locked mode, so Neovim never gets them.

- LazyVim's `Alt j/k` line move is gone: `Alt h/j/k/l` move across Neovim splits and zellij panes. Map the line move to other keys if needed.
- The Snacks picker toggles ignored files with `Alt i` and symlinks with `Alt f`. Map them to other keys if needed.

## Before cancelling IntelliJ Ultimate

- Since 2025.3, JetBrains ships one IntelliJ IDEA download. Without a subscription, the free core still has Java, JUnit, Maven/Gradle, git and the debugger. Ultimate adds Spring, database tools, the HTTP client and the profiler. Confirm the current split on the JetBrains site.
- JavaScript/TypeScript support and the Kubernetes plugin (Helm support) have been Ultimate-only. If that is still true, the free IntelliJ is no fallback for Helm chart projects: Neovim must cover them first.
- Test the Helm and JS set-up on a real chart project.
- Cancel Ultimate unless its Spring, database or Kubernetes tools are needed.
- Keep the free IntelliJ for hard Java debugging sessions during the change.
