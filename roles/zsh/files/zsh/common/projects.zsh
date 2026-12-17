#!/usr/bin/env zsh

# The folders that hold my git clones, in order: ~/Workspace on my own hosts,
# IntelliJ's default folder on the work host. A clone is one or two folders
# deep. nvim's projects picker (snacks.lua) lists the projects in them;
# review-pr (github.zsh) finds clones in them and puts its worktrees in the
# first one that holds the clone.
export PROJECT_ROOTS="$HOME/Workspace:$HOME/IdeaProjects"
