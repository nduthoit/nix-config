#!/usr/bin/env bash
# WorktreeCreate hook -- creates Claude Code's worktrees with `wt` instead of
# under <repo>/.claude/worktrees/.
#
# Runs for `claude --worktree`, the EnterWorktree tool and subagents with
# `isolation: worktree`. Claude Code sends {"name": ..., "cwd": ...} on stdin and
# reads the worktree path from the last line of stdout, so every other line goes
# to stderr. A non-zero exit makes the worktree creation fail.
#
# `wt` handles clones under ~/Code/repositories and clones with a usable origin
# URL. Any other repository, or a machine without `wt`, gets Claude Code's
# default layout.

set -euo pipefail

# The desktop app does not always start with the login shell's PATH.
PATH="/etc/profiles/per-user/$USER/bin:/run/current-system/sw/bin:$PATH"

input=$(cat)
name=$(jq -r '.name' <<<"$input")
cwd=$(jq -r '.cwd' <<<"$input")

if [ -z "$name" ] || [ "$name" = null ]; then
   echo 'worktree-create: no worktree name in the hook input' >&2
   exit 1
fi

cd "$cwd"

common=$(git rev-parse --path-format=absolute --git-common-dir)
root=$(dirname "$common")

# `wt dest` fails when `wt` cannot place a worktree for this clone.
if command -v wt >/dev/null 2>&1 && wt dest "$name" >/dev/null 2>&1; then
   wt new "$name" >&2
   wt path "$name"
   exit 0
fi

# Claude Code's default: branch worktree-<name> from origin/HEAD, under
# .claude/worktrees/.
base=$(git -C "$root" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null) || base=HEAD
dest="$root/.claude/worktrees/$name"

git -C "$root" worktree add -b "worktree-$name" "$dest" "$base" >&2
printf '%s\n' "$dest"
