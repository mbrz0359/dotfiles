#!/usr/bin/env bats
# Tests of the check-denied-words Claude hook, in a new repository with its own
# denylist. pre-commit runs them when the Claude hooks change, and CI runs them
# on each push.

bats_require_minimum_version 1.5.0

setup() {
  # No user or system git configuration: no hooks, signing or templates
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
  export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
  export XDG_CONFIG_HOME=$BATS_TEST_TMPDIR/config
  mkdir -p "$XDG_CONFIG_HOME/dotfiles"
  printf '# a comment\n  Forbidden  \n\nsecret word\n' >"$XDG_CONFIG_HOME/dotfiles/denylist"

  git init -q -b main "$BATS_TEST_TMPDIR/repo"
  cd "$BATS_TEST_TMPDIR/repo" || return
  mkdir .githooks
  touch .githooks/denied-words
  printf 'one\ntwo\nthree\n' >readme
  git add -A
  git commit -qm base
}

# Runs the hook on a tool call in the folder $1
hook() {
  jq -n --arg d "${1:-$PWD}" '{cwd: $d, tool_name: "Edit", tool_input: {}}' |
    bash "$BATS_TEST_DIRNAME/../files/hooks/check-denied-words.sh"
}

# The text the hook gives Claude
context() {
  jq -r .hookSpecificOutput.additionalContext <<<"$output"
}

@test "a clean repository gives nothing" {
  run -0 hook
  [ -z "$output" ]
}

@test "a word in an unstaged line gives the file, line and word" {
  sed -i '2s/.*/a FORBIDDEN line/' readme
  run -0 hook
  [ "$(jq -r .hookSpecificOutput.hookEventName <<<"$output")" = PostToolUse ]
  [[ $(context) == *"readme:2: forbidden"* ]]
}

@test "a staged line and a phrase count" {
  echo 'the Secret Word' >>readme
  git add readme
  run -0 hook
  [[ $(context) == *"readme:4: secret word"* ]]
}

@test "an untracked file counts, also its path" {
  mkdir sub
  printf 'x\nforbidden\n' >sub/forbidden-notes
  run -0 hook
  [[ $(context) == *"sub/forbidden-notes: forbidden"* ]]
  [[ $(context) == *"sub/forbidden-notes:2: forbidden"* ]]
}

@test "a removed line gives nothing" {
  echo forbidden >>readme
  git commit -qam word
  sed -i '$d' readme
  run -0 hook
  [ -z "$output" ]
}

@test "an added line that starts with ++ keeps the line numbers" {
  printf '++ b/x\nforbidden\n' >>readme
  run -0 hook
  [[ $(context) == *"readme:5: forbidden"* ]]
  [[ $(context) != *"x: forbidden"* ]]
}

@test "the hook finds the repository from a subfolder" {
  mkdir sub
  echo forbidden >sub/file
  run -0 hook "$PWD/sub"
  [[ $(context) == *"sub/file:1: forbidden"* ]]
}

@test "a repository without the marker gives nothing" {
  git rm -q .githooks/denied-words
  echo forbidden >>readme
  run -0 hook
  [ -z "$output" ]
}

@test "no denylist gives nothing" {
  rm "$XDG_CONFIG_HOME/dotfiles/denylist"
  echo forbidden >>readme
  run -0 hook
  [ -z "$output" ]
}

@test "a repository without commits checks the staged files" {
  git init -q -b main "$BATS_TEST_TMPDIR/new"
  cd "$BATS_TEST_TMPDIR/new" || return
  mkdir .githooks
  touch .githooks/denied-words
  echo forbidden >file
  git add -A
  run -0 hook
  [[ $(context) == *"file:1: forbidden"* ]]
}

@test "outside a repository gives nothing" {
  run -0 hook "$BATS_TEST_TMPDIR"
  [ -z "$output" ]
}
