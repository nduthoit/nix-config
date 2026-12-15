#!/bin/sh

# `gpg.ssh.program` for agent sessions. The `GIT_CONFIG_*` variables in ./settings.json
# select it.
#
# ssh-keygen asks the SSH agent for its keys before it reads the key file. The agent is
# 1Password, which can show an unlock prompt. Without the socket, ssh-keygen uses the
# key file only. Do not unset the variable for the full session: `git push` needs it.
unset SSH_AUTH_SOCK
exec ssh-keygen "$@"
