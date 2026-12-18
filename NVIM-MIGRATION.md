# Neovim migration: open items

The nvim config (`roles/vim/files/nvim`) replaces IntelliJ for code review and tests in Java and Helm chart projects. These items are still open. Delete this file when they are done.

## Tests

jdtls runs the Java tests (`lua/plugins/java.lua`), and Maven in Overseer runs the Kotlin tests (`kotlin_test.lua`).

Check a change to the test keys against these requirements:

- Each `Space t` key does the same job in Java and in Kotlin: `t` file, `r` nearest, `T` pick, `l` last, `o` output.
- Each test key goes to a runner that works in that buffer. A global key of a plugin with no runner for the language stays off.
- Results show the same way in both languages: counts in a notification, failures in Trouble (`test_report.lua`).
- A test runs the current sources: unsaved and unbuilt changes are saved and built first.

Open items:

- Kotlin debugging. kotlin-lsp has no debugger. The `lang.kotlin` dap configuration needs fwcd's `kotlin-debug-adapter`, which the config does not install. A test can be debugged by attaching to Maven's `-Dmaven.surefire.debug` (port 5005).
- Test on real projects: the Kotlin test keys, and the Java `Space t l` and `Space t o`.

## Config

- Turn on the `coding.yanky` extra: yank history picker (IntelliJ's clipboard history).
- Overseer has no templates yet: Maven goals can become templates if they are useful.

These extras were tried or considered and are not wanted:

- `editor.illuminate`: Snacks already highlights the other uses of the word under the cursor.
- `editor.refactoring`: jdtls code actions cover Java.
- `editor.outline`, `editor.aerial` (Structure view): tried, not liked.
- `editor.harpoon2`: the buffer picker and recent files cover it.
- `coding.neogen`: Claude writes most doc comments.
- `util.octo`: Diffview is the one diff UI, and octo shows only GitHub PRs, not uncommitted changes or history.
- `util.project`: `Space f p` already opens the Snacks projects picker.
- `test.core` (neotest): removed, as it had no adapter. jdtls runs the Java tests and `kotlin_test.lua` the Kotlin tests.
- `util.rest` (`.http` request files with kulala.nvim): skipped for now, the HTTP client is rarely used.

## PR review

Diffview is the one diff UI: PRs, AI changes and history. `review-pr` (zsh) opens a PR in it. `lua/review/` adds the `<leader>r` keys: in a PR, comments go to the pending GitHub review (`github.lua`); in all other diffs and files, they stay local until `<leader>rp` sends them to the Claude terminal as one prompt (`local.lua`).

Check a change to the review workflow against these requirements:

- One tool per job: one diff UI for PRs, uncommitted AI changes and git history, with the same keys and look. No second tool for a job that one already does (octo.nvim and lazygit were turned down for this).
- One review flow, whoever made the change: add, edit and delete pending comments, then send them all at once. An agent's change needs no push and no draft PR.
- Comment on a PR from the diff, as a pending GitHub review.
- Switch fast between the diff and the real file with the LSP.
- Side by side, with little noise, as in delta.
- Both the whole PR and commit by commit, one key apart.
- Show only the changes since the last review, also after a rebase or force-push.
- Open a review without a checkout, and with one in a worktree when the LSP is needed.
- Go from the git log (`Space g l`) to Diffview, also for a range of commits.

Open items:

- Test the local review on a real agent change: comment, send, then "since last review" (`<leader>rl`).
- Send the review threads of your own PR to Claude, to fix the comments of other reviewers: for example an action in the `<leader>ra` picker.
- Save `refs/reviewed/pr-<n>` when a review is submitted, not each time `review-pr` opens the PR.
- Profile the scrolling lag in Java files of large multi-module projects: jdtls on and off, then semantic tokens, inlay hints, code lens, satellite and treesitter.

## Before cancelling IntelliJ Ultimate

- Since 2025.3, JetBrains ships one IntelliJ IDEA download. Without a subscription, the free core still has Java, JUnit, Maven/Gradle, git and the debugger. Ultimate adds Spring, database tools, the HTTP client and the profiler. Confirm the current split on the JetBrains site.
- JavaScript/TypeScript support and the Kubernetes plugin (Helm support) have been Ultimate-only. If that is still true, the free IntelliJ is no fallback for Helm chart projects: Neovim must cover them first.
- Test the Helm and JS set-up on a real chart project.
- Cancel Ultimate unless its Spring, database or Kubernetes tools are needed.
- Keep the free IntelliJ for hard Java debugging sessions during the change.
