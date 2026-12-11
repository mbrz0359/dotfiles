#!/usr/bin/env bats
# Tests of the show-commit Claude hook, in a new repository. pre-commit runs
# them when the Claude hooks change, and CI runs them on each push.

bats_require_minimum_version 1.5.0

setup() {
  # No user or system git configuration: no hooks, signing or templates
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
  export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
  git init -q -b main "$BATS_TEST_TMPDIR/repo"
  cd "$BATS_TEST_TMPDIR/repo" || return
}

# Runs the hook on a Bash tool call of the command $1, in the folder $2
hook() {
  jq -n --arg c "$1" --arg d "${2:-$PWD}" '{cwd: $d, tool_input: {command: $c}}' |
    bash "$BATS_TEST_DIRNAME/../files/hooks/show-commit.sh"
}

# The text the hook gives Claude
context() {
  jq -r .hookSpecificOutput.additionalContext <<<"$output"
}

@test "a new commit shows its files and the changes outside it" {
  echo a >committed
  echo b >left-out
  git add committed
  git commit -qm first
  run -0 hook "git commit -m first"
  [ "$(jq -r .hookSpecificOutput.hookEventName <<<"$output")" = PostToolUse ]
  [[ $(context) == *"HEAD is now "*" first"* ]]
  [[ $(context) == *"committed | 1 +"* ]]
  [[ $(context) == *"?? left-out"* ]]
}

@test "a commit with global git options counts" {
  git commit -q --allow-empty -m first
  run -0 hook "git --no-pager -C . -c core.x=y commit --allow-empty -m first"
  [[ $(context) == *"HEAD is now"* ]]
}

@test "a commit in a command of several lines counts" {
  git commit -q --allow-empty -m first
  run -0 hook $'git add -A\ngit commit -m first'
  [[ $(context) == *"HEAD is now"* ]]
}

@test "an old HEAD gives nothing: the commit ran in another repository" {
  GIT_COMMITTER_DATE="$((EPOCHSECONDS - 3600)) +0000" git commit -q --allow-empty -m old
  run -0 hook "git -C ../other commit -m new"
  [ -z "$output" ]
}

@test "a command that does not commit gives nothing" {
  git commit -q --allow-empty -m first
  run -0 hook "git status"
  [ -z "$output" ]
  run -0 hook "git commit-tree HEAD^{tree}"
  [ -z "$output" ]
  run -0 hook "ls -la"
  [ -z "$output" ]
}

@test "a repository without commits gives nothing" {
  run -0 hook "git commit -m first"
  [ -z "$output" ]
}

@test "empty input gives nothing" {
  run -0 bash "$BATS_TEST_DIRNAME/../files/hooks/show-commit.sh" </dev/null
  [ -z "$output" ]
}

# With head and pipefail, git got SIGPIPE and the hook gave nothing
@test "a long file list is cut to 40 lines" {
  for i in $(seq 4000); do
    echo "$i" >"file-with-a-long-name-to-fill-the-pipe-$i"
  done
  git add -A
  git commit -qm many
  for i in $(seq 100); do
    echo x >>"file-with-a-long-name-to-fill-the-pipe-$i"
  done
  run -0 hook "git commit -m many"
  [[ $(context) == *"4000 files changed"* ]]
  [ "$(context | grep -c '^ M ')" -eq 40 ]
}
