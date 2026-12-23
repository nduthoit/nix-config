#!/bin/sh

# Git credential helper for agent sessions. It reads a token from the macOS Keychain item
# `agent-git:<host>`. The account of the item is the user name in the URL, which is the
# name of the token in ../home/agent-git.nix.
#
# It uses `security` and not git-credential-osxkeychain. The Keychain ties an item to
# the program that created it, and the path of a Nix program changes with each update.
# The Keychain would then ask for permission again.
#
# `store` and `erase` do nothing, so a failed sign-in does not delete the token.
[ "$1" = get ] || exit 0

host=
username=
while IFS='=' read -r key value; do
   [ -n "$key" ] || break
   case "$key" in
      host) host=$value ;;
      username) username=$value ;;
   esac
done
{ [ -n "$host" ] && [ -n "$username" ]; } || exit 0

token=$(/usr/bin/security find-generic-password -s "agent-git:$host" -a "$username" -w 2>/dev/null) || exit 0
printf 'password=%s\n' "$token"
