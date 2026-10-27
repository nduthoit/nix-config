#!/usr/bin/env bash
# PreToolUse hook on Bash -- blocks `git worktree add`, so that worktrees come
# from `wt new` and land under ~/Code/worktrees/.
#
# The WorktreeCreate hook does not run for worktrees created through Bash, so
# this guard covers that path. Exit code 2 blocks the tool call and shows stderr
# to Claude. On a machine without `wt`, the guard allows everything.

set -euo pipefail

PATH="/etc/profiles/per-user/$USER/bin:/run/current-system/sw/bin:$PATH"

if ! command -v wt >/dev/null 2>&1; then
   exit 0
fi

command=$(jq -r '.tool_input.command // empty')

# Also matches `git -C <dir> worktree add` and chained commands.
if grep -Eq '(^|[^[:alnum:]_-])git([[:space:]]+[^;&|]*)?[[:space:]]worktree[[:space:]]+add([[:space:]]|$)' <<<"$command"; then
   cat >&2 <<'EOF'
Do not run `git worktree add`. Create worktrees with `wt new <branch> [--from <base>]`,
which puts them under ~/Code/worktrees/ (see the worktree-layout rule). For a
repository outside ~/Code/repositories, use the EnterWorktree tool instead.
EOF
   exit 2
fi

exit 0
