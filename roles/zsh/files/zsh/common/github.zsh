#!/usr/bin/env zsh

function my-open-prs {
  gh search prs --author=@me --state=open --draft=false --limit 100 --json title,url \
          --jq '"#Review\n" + (map("\(.title)\n\(.url)") | join("\n\n"))'
}

# Go to the local clone of a GitHub PR's repository and check out the PR.
# Usage: checkout-pr <PR link or number>
function checkout-pr {
  local pr=${1:?usage: checkout-pr <PR link or number>}
  if [[ $pr == https://github.com/* ]]; then
    local repo=${${pr#https://github.com/}%/pull/*}
    # Go to the local clone of the PR's repository if this is not it
    if [[ ${(L)$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)} != ${(L)repo} ]]; then
      cd "$(zoxide query ${repo:t})" || return
      if [[ ${(L)$(gh repo view --json nameWithOwner -q .nameWithOwner)} != ${(L)repo} ]]; then
        echo "checkout-pr: no local clone of $repo found" >&2
        return 1
      fi
    fi
  fi
  gh pr checkout $pr
}

# Check out a GitHub PR and review its commits one by one in nvim (Diffview).
# Usage: review-pr <PR link or number>
function review-pr {
  local pr=${1:?usage: review-pr <PR link or number>}
  checkout-pr $pr || return
  local base
  base=$(gh pr view $pr --json baseRefName -q .baseRefName) || return
  git fetch -q origin $base || return
  nvim +"DiffviewFileHistory --range=origin/$base..HEAD"
}
