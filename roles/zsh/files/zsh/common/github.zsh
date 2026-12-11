#!/usr/bin/env zsh

function my-open-prs {
  gh search prs --author=@me --state=open --draft=false --limit 100 --json title,url \
          --jq '"#Review\n" + (map("\(.title)\n\(.url)") | join("\n\n"))'
}

# Print the name of the git remote in directory $2 (default: the current one)
# whose URL is GitHub repository $1 (owner/name), e.g. git@github.com:owner/name.git
function _github-remote {
  local url="*[@/]github.com[:/]${(b)${(L)1}}(.git|)(/|)"
  local line words
  for line in ${(f)"$(git -C ${2:-.} remote -v 2>/dev/null)"}; do
    words=(${=line}) # name, URL, (fetch) or (push)
    if [[ ${(L)words[2]} == ${~url} ]]; then
      print -r -- $words[1]
      return
    fi
  done
  return 1
}

# Print the directory of a local clone of GitHub repository $1 (owner/name):
# the current directory or a zoxide match for the name.
function _github-clone {
  local repo=${(L)1} dir
  local dirs=($PWD ${${(f)"$(zoxide query -l ${repo:t})"}:#})
  # First compare the remote URLs, which is fast
  for dir in $dirs; do
    if _github-remote $repo $dir >/dev/null; then
      print -r -- $dir
      return
    fi
  done
  # Then ask gh repo view. It knows SSH host aliases and renamed
  # repositories, but asks the GitHub API (about 0.5 s).
  for dir in $dirs; do
    if [[ ${(L)"$(cd $dir && gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)"} == $repo ]]; then
      print -r -- $dir
      return
    fi
  done
  return 1
}

# Go to the local clone of a GitHub PR's repository and check out the PR.
# Usage: checkout-pr <PR link or number>
function checkout-pr {
  local pr=${1:?usage: checkout-pr <PR link or number>}
  if [[ $pr == https://github.com/* ]]; then
    local repo=${${pr#https://github.com/}%/pull/*} dir
    if ! dir=$(_github-clone $repo); then
      echo "checkout-pr: no local clone of $repo found" >&2
      return 1
    fi
    cd $dir || return
  fi
  gh pr checkout $pr
}

# Check out a GitHub PR and review its commits one by one in nvim (Diffview).
# Usage: review-pr <PR link or number>
function review-pr {
  local pr=${1:?usage: review-pr <PR link or number>}
  checkout-pr $pr || return
  local info
  info=$(gh pr view $pr --json baseRefName,url -q '"\(.baseRefName) \(.url)"') || return
  local base=${info% *} url=${info#* }
  # The PR's base repository is not always origin, e.g. upstream in a fork clone
  local remote
  remote=$(_github-remote ${${url#https://github.com/}%/pull/*}) || remote=origin
  git fetch -q $remote $base || return
  nvim +"DiffviewFileHistory --range=$remote/$base..HEAD"
}
