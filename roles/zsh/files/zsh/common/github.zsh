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
# the current directory, a zoxide match for the name, or a clone one or two
# folders deep in PROJECT_ROOTS (projects.zsh). zoxide knows a clone only after
# a cd into it. Never a review worktree of review-pr, where a checkout would
# replace the PR under review.
function _github-clone {
  local repo=${(L)1} dir root
  local named=($PWD ${${(f)"$(zoxide query -l ${repo:t})"}:#}) clones=()
  for root in ${(s.:.)PROJECT_ROOTS}; do
    clones+=(${root:A}/{*,*/*}/.git(N:h))
  done
  for dir in $clones; do
    [[ ${(L)dir:t} == ${repo:t} ]] && named+=($dir)
  done
  named=(${(u)named:#*/.reviews/*})
  local dirs=($named ${clones:#*/.reviews/*})
  dirs=(${(u)dirs})
  # First compare the remote URLs of all candidates, which is fast
  for dir in $dirs; do
    if _github-remote $repo $dir >/dev/null; then
      print -r -- $dir
      return
    fi
  done
  # Then ask gh repo view. It knows SSH host aliases and renamed
  # repositories, but asks the GitHub API (about 0.5 s): only for the
  # candidates that have the name.
  for dir in $named; do
    if [[ ${(L)"$(cd $dir && gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)"} == $repo ]]; then
      print -r -- $dir
      return
    fi
  done
  return 1
}

# For a PR link, go to the local clone of the PR's repository. A PR number
# is a PR of the current directory's repository. In a review worktree of
# review-pr, it goes to the main clone first.
# Usage: _github-cd-clone <command name> <PR link or number>
function _github-cd-clone {
  local pr=$2
  if [[ ${PWD:A} == */.reviews/* ]]; then
    local git_dir
    git_dir=$(git rev-parse --path-format=absolute --git-common-dir) && cd ${git_dir:h} || return
  fi
  [[ $pr == https://github.com/* ]] || return 0
  local repo=${${pr#https://github.com/}%/pull/*} dir
  if ! dir=$(_github-clone $repo); then
    print -u2 "$1: no local clone of $repo found"
    return 1
  fi
  cd $dir
}

# Print the first folder of PROJECT_ROOTS (projects.zsh) that holds directory $1
function _project-root {
  local dir=${1:A} root
  for root in ${(s.:.)PROJECT_ROOTS}; do
    if [[ $dir == ${root:A}/* ]]; then
      print -r -- ${root:A}
      return
    fi
  done
  print -u2 "no folder of PROJECT_ROOTS ($PROJECT_ROOTS) holds $dir"
  return 1
}

# Go to the local clone of a GitHub PR's repository and check out the PR.
# Usage: checkout-pr <PR link or number>
function checkout-pr {
  local pr=${1:?usage: checkout-pr <PR link or number>}
  _github-cd-clone checkout-pr $pr || return
  gh pr checkout $pr
}

# Review a GitHub PR in nvim, in Diffview: the whole PR as one diff, from the
# merge base to the head. review/github.lua (nvim) adds comments, threads and the
# <leader>r keys; it gets the PR in $REVIEW_PR. Without --checkout, the diff
# shows git objects and the working tree stays as it is. --checkout checks
# out the PR in a worktree, <projects root>/.reviews/<owner>-<repo>-pr-<n>, on
# branch pr-<number>, and compares the merge base to the working tree: the
# right pane is the real file, with the LSP. It resets that branch to the PR
# (gh pr checkout --force): the branch only mirrors the PR. review-done
# removes the worktree.
# Each time it opens nvim, it saves the PR's head as refs/reviewed/pr-<n>.
# When the head changed since then, it first offers the changes since then in
# Diffview, limited to the files that the PR changes (before or now): an
# author can rebase or force-push, so it compares the two heads.
# Usage: review-pr [--checkout] <PR link or number>
function review-pr {
  local checkout=0
  if [[ $1 == --checkout ]]; then
    checkout=1
    shift
  fi
  local pr=${1:?usage: review-pr [--checkout] <PR link or number>}
  _github-cd-clone review-pr $pr || return
  local info number base url
  info=$(gh pr view $pr --json number,baseRefName,url -q '"\(.number) \(.baseRefName) \(.url)"') || return
  read -r number base url <<< $info
  local worktree
  if (( checkout )); then
    local root
    root=$(_project-root .) || return
    worktree=$root/.reviews/${${${url#https://github.com/}:h:h}/\//-}-pr-$number
  fi
  # The PR's base repository is not always origin, e.g. upstream in a fork clone
  local remote head last
  remote=$(_github-remote ${${url#https://github.com/}%/pull/*}) || remote=origin
  git fetch -q $remote $base && git fetch -q $remote pull/$number/head || return
  head=$(git rev-parse FETCH_HEAD) || return
  local merge_base
  merge_base=$(git merge-base $remote/$base $head) || return
  # review/github.lua reads the PR from REVIEW_PR. worktree is true only when the
  # working tree is the PR's checkout.
  local -x REVIEW_PR
  local json='{repo: ($url | ltrimstr("https://github.com/") | split("/")[:2] | join("/")),
    number: $number, base: $base, head: $head, worktree: ($worktree == 1)}'
  REVIEW_PR=$(jq -cn --arg url $url --argjson number $number --arg base $merge_base --arg head $head \
    --argjson worktree 0 $json) || return
  last=$(git rev-parse -q --verify refs/reviewed/pr-$number)
  if [[ -n $last && $last != $head ]]; then
    if read -q "?PR #$number changed since you last opened it. Show only the changes since then? [y/N] "; then
      print
      local files=(${(f)"$( { git -c core.quotePath=false diff --name-only $remote/$base...$last
        git -c core.quotePath=false diff --name-only $remote/$base...$head; } | sort -u)"})
      # Diffview reads a backslash as an escape and a space as the end of a path
      files=(${files//\\/\\\\})
      files=(${files// /\\ })
      git update-ref refs/reviewed/pr-$number $head || return
      nvim +"DiffviewOpen $last..$head -- $files"
      return
    fi
    print
  fi
  if (( checkout )); then
    if [[ -d $worktree ]]; then
      (cd $worktree && gh pr checkout --force --branch pr-$number $number) || return
    else
      mkdir -p ${worktree:h} && gh pr checkout --force --branch pr-$number --worktree $worktree $number || return
    fi
    cd $worktree || return
    REVIEW_PR=$(jq -cn --arg url $url --argjson number $number --arg base $merge_base --arg head $head \
      --argjson worktree 1 $json) || return
  fi
  git update-ref refs/reviewed/pr-$number $head || return
  if (( checkout )); then
    nvim +"DiffviewOpen $merge_base"
  else
    nvim +"DiffviewOpen $merge_base..$head"
  fi
}

# Remove a review worktree that review-pr --checkout made: the worktree, its
# branch and its jdtls data. Refuses when the worktree has uncommitted changes.
# Usage: review-done [worktree]   (default: the current one)
#        review-done --all        (each one whose PR is merged or closed)
function review-done {
  if [[ $1 == --all ]]; then
    local root worktree state
    for root in ${(s.:.)PROJECT_ROOTS}; do
      for worktree in $root/.reviews/*-pr-<->(N/); do
        state=$(cd $worktree && gh pr view ${worktree##*-pr-} --json state -q .state) || continue
        [[ $state == OPEN ]] || _review-remove $worktree
      done
    done
    return
  fi
  local worktree
  worktree=${1:-$(git rev-parse --show-toplevel)} || return
  if [[ ${worktree:A} != */.reviews/*-pr-<-> ]]; then
    print -u2 "review-done: ${worktree:A} is not a worktree of review-pr --checkout"
    return 1
  fi
  _review-remove $worktree
}

function _review-remove {
  local worktree=${1:A} git_dir branch
  if [[ -n $(git -C $worktree status --porcelain) ]]; then
    print -u2 "review-done: $worktree has uncommitted changes"
    return 1
  fi
  git_dir=$(git -C $worktree rev-parse --path-format=absolute --git-common-dir) || return
  branch=$(git -C $worktree symbolic-ref -q --short HEAD)
  # Leave the worktree before it goes
  [[ ${PWD:A}/ == $worktree/* ]] && cd ${git_dir:h}
  git --git-dir=$git_dir worktree remove $worktree || return
  # Only the branch that review-pr made: another one can hold unpushed commits
  [[ $branch == pr-${worktree##*-pr-} ]] && git --git-dir=$git_dir branch -q -D $branch
  # LazyVim names the jdtls data folder after the project folder
  rm -rf ${XDG_CACHE_HOME:-$HOME/.cache}/nvim/jdtls/${worktree:t}
  print -r -- "review-done: removed $worktree"
}
