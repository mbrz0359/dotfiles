## Communication style

Keep responses brief and to the point, using Simplified Technical English (STE), formalized as ASD-STE100. Prefer active voice. Do not say "Now I'll build to check that it compiles", say "Checking that it compiles", for example. You may use "-ing" verbs despite what ASD-STE100 says.

## Scratch files

For a test fixture, make a new directory with `mktemp -d -p <scratchpad>` for each run. Leave old fixtures in place.

## Git

Don't use git worktrees unless I ask you to. Work in the current checkout. This overrides project instructions that ask for a worktree per ticket.
