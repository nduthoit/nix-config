---
trigger: model_decision
description: How ~/Code is laid out, and how to create a working copy for another branch
---

# Git Worktree Layout

## Where code lives

Two trees under `~/Code` mirror each other:

   * `repositories/<host>/<namespace>/<repo>/` — the canonical clone, one per remote
   * `worktrees/<host>/<namespace>/<repo>/<branch-slug>/` — one directory per branch
   * `workdir/` — scratch space, not managed

A worktree path is the repository path with `repositories` swapped for `worktrees`, plus a
branch slug. The slug is the branch name with `/` replaced by `-`, so
`alice/123-fix-links` becomes `alice-123-fix-links`.

The full namespace is kept because repository names are not unique. One host can hold both
`team-a/packer` and `team-b/infra/packer`.

A clone outside `~/Code/repositories`, for example `~/.config/nix-config`, takes the
`<host>/<namespace>/<repo>` part from its `origin` URL. Its worktrees also go under
`~/Code/worktrees/`. A clone without a usable `origin` gets no `wt` worktrees.

## One branch per working tree

Git allows a branch to be checked out in one working tree only. Inside a worktree,
`git checkout <other-branch>` fails when that branch is open somewhere else.

Do not retry the checkout, and do not force it. Create a worktree for that branch instead.

## Creating and removing worktrees

Use the `wt` helper. It works from a canonical clone or from another worktree.

```txt
wt new <branch> [--from <base>] [--no-install]   create a worktree
wt ls                                            list all worktrees
wt rm <branch> [--force]                         remove a worktree
wt cd <branch>                                   change to a worktree
wt path <branch>                                 print a worktree path
wt dest <branch>                                 print the path wt new would use
```

`wt new` handles an existing local branch, a branch that exists only on `origin`, and a new
branch cut from `origin/HEAD`. It also copies `.envrc` and runs `direnv allow`. For npm
repositories (with a `package-lock.json`), it also seeds `node_modules`. It does not install
dependencies for other package managers.

`wt cd` is a fish function, because a child process cannot change the directory of the
shell that called it. From any other shell, and from a non-interactive tool, use `cd "$(wt
path <branch>)"` instead.

`wt path` prints the path of a worktree that exists. It looks in the current repository
first. If the branch has no worktree there, or you are not in a repository at all, it
searches every repository. A name that matches two repositories is an error, and the
command lists both paths. `wt rm` never searches outside the current repository.

## Do not reinstall dependencies without cause

`wt new` copies `node_modules` with APFS clone copies. The blocks are shared with the
source worktree, so the copy costs no disk space until a file changes.

A full reinstall deletes the directory first, which unshares every block and spends the
full size in real disk. That is 1.8 GB for a large repository.

`wt new` already compares the lockfile against its source and reinstalls only when the two
differ. Do not run `npm ci` to "make sure the dependencies are fresh".

Note that `du` reports the full apparent size for a cloned directory. Only `df` shows what
the disk actually holds.

## Removing worktrees

Before you remove a worktree, check the folder of every Claude Code session that is not
archived. In the desktop app, `mcp__ccd_session_mgmt__list_sessions` gives each `cwd`. Keep
each worktree that a session uses, even when git says that it is safe to remove. If you
remove it, the session gets stuck.

Keep a worktree for any of these reasons:

   * a Claude Code session uses it as its folder
   * it has uncommitted changes
   * it has commits that are not pushed

`git status` does not show ignored files, for example build output. `wt rm --force` and
`git worktree remove --force` delete them too.

## Claude Code worktrees

A `WorktreeCreate` hook sends the worktrees of `claude --worktree`, the `EnterWorktree`
tool and isolated subagents through `wt new`. A `PreToolUse` hook blocks
`git worktree add` in Bash. Use `wt new` instead.

Worktrees under `<repo>/.claude/worktrees/` still come from the desktop app's Worktree
setting, and from clones that `wt` cannot place. Those are tool-managed. Do not remove
them with `wt rm`, and do not start work in them by hand.
