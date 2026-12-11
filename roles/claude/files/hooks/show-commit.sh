#!/usr/bin/env bash
# Claude Code PostToolUse hook for Bash. After a command that runs git commit, it gives Claude the files in HEAD
# and the changes still outside it. A commit can leave part of the work behind without an error (an edit made after
# git add or git mv stays unstaged), and a check of only the subject line misses that.
set -euo pipefail

# One jq call: the two values end with NUL, because the command can hold newlines.
{ IFS= read -r -d '' cwd; IFS= read -r -d '' cmd; } < <(jq -j '.cwd // "", "\u0000", .tool_input.command // "", "\u0000"') ||
  exit 0
[[ $cmd == *git* ]] || exit 0

# git and its global options (-C and -c take a value), as in guard-history-rewrite.sh
git="git([[:space:]]+(-[cC][[:space:]]+(\"[^\"]*\"|'[^']*'|[^[:space:]]+)|-[^[:space:]]+))*[[:space:]]+"
commit="${git}commit([[:space:]]|\$)"
grep -Eq "$commit" <<<"$cmd" || exit 0
# A commit made in another repository, or git commit only as text (a heredoc), leaves an old HEAD here
committed=$(git -C "${cwd:-.}" log -1 --format=%ct 2>/dev/null) || exit 0
((EPOCHSECONDS - committed <= 60)) || exit 0

# Not head: with pipefail, git gets SIGPIPE on a long list and the script ends.
files=$(git -C "${cwd:-.}" show --stat=120 --stat-count=40 --format='HEAD is now %h %s' HEAD)
left=$(git -C "${cwd:-.}" status --short | sed -n 1,40p)
context="After git commit in ${cwd:-.}: ${files}

Changes not in HEAD (git status --short):
${left:-none}

Make sure that HEAD holds all of the work this commit was for."

jq -n --arg context "$context" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $context}}'
