# Shell Tools

## Use fd and rg

In shell commands, use `fd` instead of `find`, and `rg` instead of `grep`. This also
applies to a `grep` at the end of a pipe.

## Search hidden and ignored paths

`fd` and `rg` skip hidden files and files that `.gitignore` excludes. To search a path such
as `.claude/` or `node_modules/`, add the flags:

```bash
fd -H -I worktrees ~/.config/nix-config
rg --hidden --no-ignore 'pattern' .
```
