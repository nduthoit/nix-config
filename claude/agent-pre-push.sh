#!/bin/sh

# Git `pre-push` hook for agent sessions. ./agent.gitconfig selects it. It refuses a
# push that updates or deletes `master` or `main` on the remote.
#
# This prevents mistakes. It is not a security boundary: only a protected branch on the
# server is.
while read -r _local_ref _local_oid remote_ref _remote_oid; do
   case "$remote_ref" in
      refs/heads/master | refs/heads/main)
         echo "Agents must not push to ${remote_ref#refs/heads/}. Push a branch and open a" \
            "merge request, or ask the user to push." >&2
         exit 1
         ;;
   esac
done
