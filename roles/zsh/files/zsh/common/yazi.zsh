#!/usr/bin/env zsh

# Start yazi with y. Quit with q to cd to its last folder, or with Q to stay.
# A child process can't change the shell's folder, so yazi writes it to a
# file and this function reads it.
function y {
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
  command yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  [[ -n "$cwd" && "$cwd" != "$PWD" ]] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}
