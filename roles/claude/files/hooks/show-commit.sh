#!/usr/bin/env bash
# Claude Code PostToolUse hook for Bash. After a command that runs git commit, it gives Claude the files in HEAD
# and the changes still outside it. A commit can leave part of the work behind without an error (an edit made after
# git add or git mv stays unstaged), and a check of only the subject line misses that.
set -euo pipefail

input=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")

commit='git([[:space:]]+-[cC][[:space:]]+[^[:space:]]+)*[[:space:]]+commit([[:space:]]|$)'
grep -Eq "$commit" <<<"$cmd" || exit 0
git -C "${cwd:-.}" rev-parse --verify -q HEAD >/dev/null 2>&1 || exit 0

files=$(git -C "${cwd:-.}" show --stat=120 --format='HEAD is now %h %s' HEAD | head -40)
left=$(git -C "${cwd:-.}" status --short | head -40)
context="After git commit in ${cwd:-.}: ${files}

Changes not in HEAD (git status --short):
${left:-none}

Make sure that HEAD holds all of the work this commit was for."

jq -n --arg context "$context" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $context}}'
