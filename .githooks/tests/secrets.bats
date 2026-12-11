#!/usr/bin/env bats
# Tests of check-secrets and commit-msg, in a new repository with fake
# encrypted files: they need no vault password. pre-commit runs them when the
# hooks change, and CI runs them on each push.

bats_require_minimum_version 1.5.0

# A fake encrypted file: the hooks read only the header
vault() {
  # shellcheck disable=SC2016 # a literal $
  printf '$ANSIBLE_VAULT;1.1;AES256\n%s\n' "${1:-3132}"
}

setup() {
  # No user or system git configuration: no hooks, signing or templates
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
  export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
  export XDG_CONFIG_HOME=$BATS_TEST_TMPDIR/config
  mkdir -p "$XDG_CONFIG_HOME/dotfiles"
  printf '# a comment\nForbidden\n' >"$XDG_CONFIG_HOME/dotfiles/denylist"

  git init -q -b main "$BATS_TEST_TMPDIR/repo"
  cd "$BATS_TEST_TMPDIR/repo" || return
  mkdir .githooks secret keys
  cp "$BATS_TEST_DIRNAME"/../{check-secrets,commit-msg,denied-words} .githooks/
  cat >.gitattributes <<'EOF'
secret/**        vault=a-secret
secret/special   vault=the-special-secret
keys/key         vault=a-key
EOF
  vault >secret/a
  vault >secret/special
  vault >keys/key
  echo plain >readme
  git add -A
  git commit -qm base
}

check() {
  run "$@" .githooks/check-secrets
}

message() {
  printf '%s\n' "$1" >"$BATS_TEST_TMPDIR/message"
  run "${@:2}" .githooks/commit-msg "$BATS_TEST_TMPDIR/message"
}

@test "an unchanged repository passes" {
  check -0
}

@test "a changed encrypted file passes, and check-secrets prints it" {
  vault 4142 >secret/a
  git add -A
  run -0 bash -c '.githooks/check-secrets | tr "\0" "\n"'
  [ "$output" = secret/a ]
}

@test "a new plaintext file in an encrypted path fails" {
  echo plain >secret/new
  git add -A
  check -1
  [[ $output == *"secret/new is staged as plaintext"* ]]
}

@test "an encrypted file without the attribute fails" {
  vault >other
  git add -A
  check -1
  [[ $output == *"other is encrypted: mark it"* ]]
}

@test "a file that HEAD has encrypted stays encrypted after its line goes" {
  sed -i '/^keys/d' .gitattributes
  echo plain >keys/key
  git add -A
  check -1
  [[ $output == *"keys/key is encrypted in HEAD"* ]]
}

@test "a .gitattributes change checks files that are not staged" {
  sed -i '/^keys/d' .gitattributes
  git add -A
  check -1
  [[ $output == *"keys/key is encrypted: mark it"* ]]
}

@test "marking a tracked plaintext file fails" {
  echo 'readme vault=a-readme' >>.gitattributes
  git add -A
  check -1
  [[ $output == *"readme is staged as plaintext"* ]]
}

@test "-vault exempts a plaintext file from a pattern" {
  echo plain >secret/plain
  echo 'secret/plain -vault' >>.gitattributes
  git add -A
  check -0
}

@test "a vault attribute without a name fails" {
  vault >keys/other
  echo 'keys/other vault' >>.gitattributes
  git add -A
  check -1
  [[ $output == *"needs a generic name"* ]]
}

@test "a denied word in an added line fails" {
  echo 'a forbidden line' >>readme
  git add -A
  check -1
  [[ $output == *"readme has denied words: forbidden"* ]]
}

@test "a denied word in a path fails" {
  echo plain >Forbidden.txt
  git add -A
  check -1
  [[ $output == *"has denied words"* ]]
}

@test "a denied word in a removed line passes" {
  echo 'a forbidden line' >>readme
  git add -A
  git commit -qm word
  echo plain >readme
  git add -A
  check -0
}

@test "a commit of one kind of encrypted file needs the generic message" {
  vault 4142 >secret/a
  git add -A
  message "Update a secret" -0
  message "Update the secret API token" -1
  [[ $output == *'must be "Add a secret", "Update a secret" or "Remove a secret"'* ]]
}

@test "a more specific line gives the name" {
  vault 4142 >secret/special
  git add -A
  message "Update the special secret" -0
}

@test "a commit of two kinds of encrypted file fails" {
  vault 4142 >secret/a
  vault 4142 >keys/key
  git add -A
  message "Update a secret" -1
  [[ $output == *"different kinds"* ]]
}

@test "a commit with a plaintext file takes any message" {
  vault 4142 >secret/a
  echo more >>readme
  git add -A
  message "Change the readme" -0
}

@test "a new encrypted file with its .gitattributes line is not mixed" {
  vault >keys/new
  echo 'keys/new vault=a-key' >>.gitattributes
  git add -A
  message "Add a key" -0
}

@test "a renamed encrypted file needs the generic message" {
  git mv secret/a secret/b
  message "Update a secret" -0
  message "Rename a to b" -1
}

@test "a deleted encrypted file takes its name from HEAD" {
  git rm -q keys/key
  sed -i '/^keys/d' .gitattributes
  git add -A
  message "Remove a key" -0
  message "Remove the deploy key" -1
}

@test "a denied word in the message fails" {
  echo more >>readme
  git add -A
  message "Add the FORBIDDEN feature" -1
  [[ $output == *"denied words: FORBIDDEN"* ]]
}
