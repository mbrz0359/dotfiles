#!/usr/bin/env bash
# Claude Code PostToolUse hook for the tools that change files. In a repository that keeps words out of its commits
# (it has .githooks/denied-words), it tells Claude where the uncommitted changes hold a word from the denylist, so
# Claude removes it when it writes it. The repository's pre-commit hook rejects the word only at commit time.
set -euo pipefail

cwd=$(jq -r '.cwd // ""') || exit 0
top=$(git -C "${cwd:-.}" rev-parse --show-toplevel 2>/dev/null) || exit 0
# Only a marker: the hook runs no code from the repository
[ -f "$top/.githooks/denied-words" ] || exit 0
# The list that .githooks/denied-words reads, read the same way
list=${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/denylist
[ -f "$list" ] || exit 0
words=$(sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' -e '/^#/d' "$list")
[ -n "$words" ] || exit 0

cd "$top"
# A repository without commits compares with the empty tree
head=$(git rev-parse -q --verify HEAD) || head=$(git hash-object -t tree /dev/null)
mapfile -d '' -t untracked < <(git ls-files -z --others --exclude-standard)
wait "$!"
# Paths and added lines: from the diff on stdin (-), and all of each untracked file. Without textconv, encrypted
# files stay encrypted. Header lines come only between "diff --git" and the first hunk: an added line can start
# with +++ too. An untracked file awk can't read gives no error.
found=$(git diff --no-textconv --no-ext-diff -U0 "$head" | awk -v words="$words" '
  BEGIN { n = split(tolower(words), word, "\n") }
  function check(text, where,   lower, i) {
    lower = tolower(text)
    for (i = 1; i <= n; i++) if (index(lower, word[i])) print where ": " word[i]
  }
  FILENAME != "-" { if (FNR == 1) check(FILENAME, FILENAME); check($0, FILENAME ":" FNR); next }
  /^diff --git / { header = 1; file = ""; next }
  header && /^\+\+\+ b\// { file = substr($0, 7); check(file, file); next }
  /^@@/ { header = 0; match($0, /\+[0-9]+/); line = substr($0, RSTART + 1, RLENGTH - 1); next }
  !header && file != "" && /^\+/ { check(substr($0, 2), file ":" line); line++ }
' - "${untracked[@]}" 2>/dev/null | sed -n 1,20p) || true
[ -n "$found" ] || exit 0

context="The uncommitted changes hold words from the denylist (see .githooks/denied-words), which pre-commit rejects.
Remove each one now: name the generic tool or language instead, or leave the name out.
${found}"
jq -n --arg context "$context" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $context}}'
