#!/bin/sh

# `gpg.ssh.program` for agent sessions. ./agent.gitconfig selects it.
#
# ssh-keygen asks the SSH agent for its keys before it reads the key file. The agent is
# 1Password, which can show an unlock prompt. Without the socket, ssh-keygen uses the
# key file only. Do not unset the variable for the full session: a push over SSH needs it.
unset SSH_AUTH_SOCK
exec ssh-keygen "$@"
