#!/usr/bin/env bash
# PreToolUse hook on Bash -- blocks `git push --no-verify`, which skips the pre-push
# hook that protects `master` and `main` (see ../agent-pre-push.sh).
#
# Exit code 2 blocks the tool call and shows stderr to Claude.

set -euo pipefail

PATH="/etc/profiles/per-user/$USER/bin:/run/current-system/sw/bin:$PATH"

command=$(jq -r '.tool_input.command // empty')

# Also matches `git -C <dir> push`, chained commands, and the short forms of the option
# that git accepts, for example `--no-veri`.
if grep -Eq '(^|[^[:alnum:]_-])git([[:space:]]+[^;&|]*)?[[:space:]]push[[:space:]]([^;&|]*[[:space:]])?--no-ver[a-z]*([[:space:];&|)]|$)' <<<"$command"; then
   cat >&2 <<'EOF'
Do not run `git push --no-verify`. It skips the hook that protects `master` and `main`.
If a different pre-push hook fails, fix the cause or ask the user.
EOF
   exit 2
fi

exit 0
