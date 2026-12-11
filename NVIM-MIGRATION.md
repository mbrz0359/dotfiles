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
- `util.octo`: the Snacks GitHub pickers already review PRs, the extra takes their `Space g p/P` keys, and new review features go into the work review UI.
- `util.project`: `Space f p` already opens the Snacks projects picker.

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
