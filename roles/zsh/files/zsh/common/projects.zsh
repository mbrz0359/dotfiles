#!/usr/bin/env zsh

# The folders that hold my git clones, in order: ~/Workspace on my own hosts,
# IntelliJ's default folder on the work host. nvim's projects picker
# (snacks.lua) lists the projects in them; review-pr (github.zsh) puts its
# worktrees in the first one that holds the clone.
export PROJECT_ROOTS="$HOME/Workspace:$HOME/IdeaProjects"
