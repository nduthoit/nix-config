# wt — create and manage git worktrees under ~/Code/worktrees/
#
# The worktree tree mirrors the repository tree:
#
#    ~/Code/repositories/<host>/<namespace...>/<repo>/
#    ~/Code/worktrees/<host>/<namespace...>/<repo>/<branch-slug>/
#
# A worktree path is the repository path with `repositories` swapped for
# `worktrees`, plus one directory per branch. The full namespace is kept
# because repository names are not unique: one host can hold both
# team-a/packer and team-b/infra/packer.
#
# A clone outside ~/Code/repositories, such as ~/.config/nix-config, gets the
# same <host>/<namespace...>/<repo> part from its origin URL instead.
#
# Installed as a standalone bash script (via writeShellApplication) rather
# than a shell function, so it works the same from fish, bash, and non-shell
# tools. writeShellApplication injects `set -euo pipefail`; every command
# below that is allowed to fail is guarded accordingly.

wt_help() {
   echo 'Usage:'
   echo '   wt new <branch> [--from <base>] [--no-install]   create a worktree'
   echo '   wt ls                                            list all worktrees'
   echo '   wt rm <branch> [--force]                         remove a worktree'
   echo '   wt cd <branch>                                   change to a worktree'
   echo '   wt path <branch>                                 print a worktree path'
   echo '   wt dest <branch>                                 print the path wt new would use'
}

# ---------------------------------------------------------------------------
# Path helpers
# ---------------------------------------------------------------------------

# Absolute path of the canonical clone, even when called from inside a worktree.
wt_repo_root() {
   local common
   common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || common=''

   if [ -z "$common" ]; then
      echo 'wt: not inside a git repository' >&2
      return 1
   fi

   dirname "$common"
}

# The <host>/<namespace...>/<repo> part of the origin URL. Handles both
# `git@host:ns/repo.git` and `scheme://[user@]host[:port]/ns/repo[.git]`.
wt_rel_from_origin() {
   local root=$1 url authority host rest
   url=$(git -C "$root" remote get-url origin 2>/dev/null) || url=''

   case "$url" in
      *://*)
         url=${url#*://}
         authority=${url%%/*}
         rest=${url#*/}
         authority=${authority##*@}
         host=${authority%%:*}
         ;;
      *:*)
         authority=${url%%:*}
         rest=${url#*:}
         host=${authority##*@}
         ;;
      *)
         return 1
         ;;
   esac

   rest=${rest%/}
   rest=${rest%.git}

   # A host, a namespace and a repository name are all required, and no part may
   # climb out of ~/Code/worktrees.
   case "/$host/$rest/" in
      *//* | */./* | */../*)
         return 1
         ;;
   esac

   if [ "$rest" = "${rest#*/}" ]; then
      return 1
   fi

   printf '%s/%s\n' "$host" "$rest"
}

# The repository path with the ~/Code/repositories/ prefix removed. A clone
# outside that folder gets the same path from its origin URL.
wt_rel() {
   local root=$1 repos="$HOME/Code/repositories"

   case "$root" in
      "$repos"/*)
         printf '%s\n' "${root#"$repos"/}"
         return 0
         ;;
   esac

   if ! wt_rel_from_origin "$root"; then
      echo "wt: $root is not under $repos and has no usable origin remote" >&2
      return 1
   fi
}

# Branch name as a single directory name. `alice/123-foo` becomes
# `alice-123-foo`. The owner prefix is kept, because it says whose branch
# this is when you review someone else's merge request.
wt_slug() {
   printf '%s\n' "${1//\//-}"
}

# The path a worktree for this branch takes in the current repository. The
# directory does not have to exist. `wt new` and `wt rm` both need that, because
# one creates the directory and the other must name it before it is gone.
wt_path_for() {
   local root rel
   root=$(wt_repo_root) || return 1
   rel=$(wt_rel "$root") || return 1

   printf '%s\n' "$HOME/Code/worktrees/$rel/$(wt_slug "$1")"
}

# Every worktree whose directory name matches this slug, in any repository.
#
# A worktree holds a .git file, so the -f test keeps out directories that only
# share the name.
wt_find() {
   local slug=$1 base="$HOME/Code/worktrees" d

   if [ ! -d "$base" ]; then
      return 0
   fi

   while IFS= read -r d; do
      if [ -f "$d/.git" ]; then
         printf '%s\n' "$d"
      fi
   done < <(find "$base" -maxdepth 8 -type d -name "$slug" 2>/dev/null | sort)
}

# The path of an existing worktree. The current repository is searched first. If
# the branch has no worktree here, or you are not in a repository at all, every
# repository is searched. Two repositories can hold the same branch name, so an
# ambiguous name is an error rather than a guess.
wt_path() {
   if [ -z "${1:-}" ]; then
      echo 'wt: usage: wt path <branch>' >&2
      return 1
   fi

   local dest slug matches
   dest=$(wt_path_for "$1" 2>/dev/null) || dest=''

   if [ -n "$dest" ] && [ -d "$dest" ]; then
      printf '%s\n' "$dest"
      return 0
   fi

   slug=$(wt_slug "$1")
   mapfile -t matches < <(wt_find "$slug")

   case ${#matches[@]} in
      0)
         echo "wt: no worktree named '$slug'" >&2
         return 1
         ;;
      1)
         printf '%s\n' "${matches[0]}"
         ;;
      *)
         echo "wt: '$slug' matches more than one worktree:" >&2
         printf '   %s\n' "${matches[@]}" >&2
         return 1
         ;;
   esac
}

# ---------------------------------------------------------------------------
# node_modules seeding
# ---------------------------------------------------------------------------

# Print the first directory that holds <name>: the canonical clone first, because
# it tracks master, then each worktree in turn.
wt_find_source() {
   local root=$1 name=$2 w

   if [ -e "$root/$name" ]; then
      printf '%s\n' "$root"
      return 0
   fi

   while IFS= read -r w; do
      if [ -e "$w/$name" ]; then
         printf '%s\n' "$w"
         return 0
      fi
   done < <(git -C "$root" worktree list --porcelain | sed -n 's/^worktree //p')

   return 1
}

# Copy every node_modules from the seed with APFS clone copies.
#
# This costs no disk space. The blocks are shared until a file changes. A 1.8 GB
# node_modules takes about 30 seconds and adds 0 bytes to `df`.
#
# /bin/cp is called by absolute path on purpose. The GNU coreutils `cp` from nix
# comes first on PATH and rejects -c, which is the flag that makes this free.
wt_clone_node_modules() {
   local seed=$1 dest=$2 nm rel target

   if [ ! -x /bin/cp ]; then
      echo 'wt: /bin/cp not found, skipping node_modules' >&2
      return 1
   fi

   # Copy only a node_modules whose parent directory is part of the new checkout.
   # The seed also holds untracked trees, such as the Claude Code worktrees under
   # .claude/worktrees/, each with its own full node_modules. Without this check,
   # every one of them is cloned into the new worktree, at about 30 seconds each.
   # .claude is pruned so that find does not walk those trees at all.
   while IFS= read -r nm; do
      rel=${nm#"$seed"/}
      target="$dest/$rel"

      if [ -e "$target" ] || [ ! -d "$(dirname "$target")" ]; then
         continue
      fi

      echo "wt: clone $rel"
      /bin/cp -c -R "$nm" "$target"
   done < <(find "$seed" -maxdepth 6 -name .claude -prune -o -name node_modules -type d -prune -print 2>/dev/null)
}

# True when the two directories hold the same package-lock.json.
wt_lockfile_matches() {
   local seed=$1 dest=$2 a b

   if [ ! -f "$seed/package-lock.json" ] || [ ! -f "$dest/package-lock.json" ]; then
      return 1
   fi

   a=$(shasum -a 256 "$seed/package-lock.json" | cut -d' ' -f1)
   b=$(shasum -a 256 "$dest/package-lock.json" | cut -d' ' -f1)

   [ "$a" = "$b" ]
}

# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

wt_new() {
   local from='' no_install=0 branch=''

   while [ $# -gt 0 ]; do
      case "$1" in
         --from)
            if [ $# -lt 2 ]; then
               echo 'wt: --from needs a value' >&2
               return 1
            fi
            from=$2
            shift 2
            ;;
         --from=*)
            from=${1#--from=}
            shift
            ;;
         --no-install)
            no_install=1
            shift
            ;;
         -*)
            echo "wt: unknown option '$1'" >&2
            return 1
            ;;
         *)
            branch=$1
            shift
            ;;
      esac
   done

   if [ -z "$branch" ]; then
      echo 'wt: usage: wt new <branch> [--from <base>] [--no-install]' >&2
      return 1
   fi

   local root rel dest
   root=$(wt_repo_root) || return 1
   rel=$(wt_rel "$root") || return 1
   dest="$HOME/Code/worktrees/$rel/$(wt_slug "$branch")"

   if [ -e "$dest" ]; then
      echo "wt: $dest already exists" >&2
      return 1
   fi

   mkdir -p "$(dirname "$dest")"

   # Three cases, resolved explicitly so that git never has to guess.
   if git -C "$root" show-ref --verify --quiet "refs/heads/$branch"; then
      git -C "$root" worktree add --relative-paths "$dest" "$branch" || return 1
   elif git -C "$root" show-ref --verify --quiet "refs/remotes/origin/$branch"; then
      git -C "$root" worktree add --relative-paths --track -b "$branch" "$dest" "origin/$branch" || return 1
   else
      local base=$from head

      if [ -z "$base" ]; then
         head=$(git -C "$root" symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null) || head=''
         if [ -n "$head" ]; then
            base=${head#refs/remotes/}
         else
            base=origin/master
         fi
      fi

      echo "wt: new branch $branch from $base"
      git -C "$root" worktree add --relative-paths -b "$branch" "$dest" "$base" || return 1
   fi

   # .envrc is untracked, so a new worktree never has one.
   local envrc_src
   if envrc_src=$(wt_find_source "$root" .envrc); then
      cp "$envrc_src/.envrc" "$dest/.envrc"
      if command -v direnv >/dev/null 2>&1; then
         direnv allow "$dest"
      fi
   fi

   local seed
   seed=$(wt_find_source "$root" node_modules) || seed=''

   # Only npm is supported. Without a package-lock.json, leave dependencies alone.
   if [ -z "$seed" ] || [ ! -f "$seed/package-lock.json" ]; then
      echo "wt: $dest"
      return 0
   fi

   # Check the lockfile before the copy. `npm ci` deletes node_modules first, so
   # a clone copy in front of it is wasted work.
   if wt_lockfile_matches "$seed" "$dest"; then
      wt_clone_node_modules "$seed" "$dest" || true
   elif [ "$no_install" = 1 ]; then
      # shellcheck disable=SC2016  # the backticks are literal, not an expansion
      echo 'wt: lockfile differs from the seed. Run `npm ci` yourself.'
   else
      echo 'wt: lockfile differs from the seed, so a clone copy is not safe.'
      echo 'wt: running npm ci. This costs full install time and disk space.'
      # The checkout is complete at this point, so a failed install is a warning.
      # An error here makes the WorktreeCreate hook of Claude Code fail, and an
      # expired registry token then stops every new session.
      if ! (cd "$dest" && npm ci); then
         echo "wt: warning: npm ci failed, so $dest has no usable node_modules." >&2
         # shellcheck disable=SC2016  # the backticks are literal, not an expansion
         echo 'wt: fix the npm error above, then run `npm ci` in the worktree.' >&2
      fi
   fi

   echo "wt: $dest"
}

wt_ls() {
   local base="$HOME/Code/worktrees"

   if [ ! -d "$base" ]; then
      echo 'wt: no worktrees yet'
      return 0
   fi

   local bold='' normal=''
   if [ -t 1 ]; then
      bold=$'\033[1m'
      normal=$'\033[0m'
   fi

   # A worktree holds a .git file. A canonical clone holds a .git directory, so
   # -type f lists worktrees only.
   #
   # Every worktree of one repo repeats that repo's whole namespace, which is
   # long. Print the repo once as a heading and list only the slug under it.
   local last_repo='' g w rel slug repo branch dirty

   while IFS= read -r g; do
      w=$(dirname "$g")
      rel=${w#"$base"/}
      slug=$(basename "$rel")
      repo=$(dirname "$rel")

      if [ "$repo" != "$last_repo" ]; then
         if [ -n "$last_repo" ]; then
            echo
         fi
         printf '%s%s%s\n' "$bold" "$repo" "$normal"
         last_repo=$repo
      fi

      branch=$(git -C "$w" rev-parse --abbrev-ref HEAD 2>/dev/null) || branch=''
      dirty=$(git -C "$w" status --porcelain 2>/dev/null | wc -l | tr -d ' ') || dirty=0

      printf '   %-48s %5s dirty' "$slug" "$dirty"

      # The slug is the branch with / replaced by -. Print the branch only when
      # it does not match, which means the worktree was moved or re-pointed.
      if [ "$(wt_slug "$branch")" != "$slug" ]; then
         printf '   [%s]' "$branch"
      fi

      echo
   done < <(find "$base" -maxdepth 8 -name .git -type f 2>/dev/null | sort)
}

wt_rm() {
   local force=() branch=''

   while [ $# -gt 0 ]; do
      case "$1" in
         -f | --force)
            force=(--force)
            shift
            ;;
         -*)
            echo "wt: unknown option '$1'" >&2
            return 1
            ;;
         *)
            branch=$1
            shift
            ;;
      esac
   done

   if [ -z "$branch" ]; then
      echo 'wt: usage: wt rm <branch> [--force]' >&2
      return 1
   fi

   # wt_path_for, not wt_path: removal stays inside the current repository. A
   # search that reaches another repository must never delete anything.
   local root dest
   root=$(wt_repo_root) || return 1
   dest=$(wt_path_for "$branch") || return 1

   if [ ! -d "$dest" ]; then
      echo "wt: $dest does not exist" >&2
      return 1
   fi

   # Without --force, git refuses when the worktree is dirty, which is what you
   # want by default. --force discards those changes.
   if ! git -C "$root" worktree remove "${force[@]}" "$dest"; then
      echo 'wt: refused. Commit or stash your changes, or pass --force.' >&2
      return 1
   fi

   git -C "$root" worktree prune
   echo "wt: removed $dest"
}

# ---------------------------------------------------------------------------
# Dispatch
# ---------------------------------------------------------------------------

main() {
   local cmd=${1:-}
   if [ $# -gt 0 ]; then
      shift
   fi

   case "$cmd" in
      new)
         wt_new "$@"
         ;;
      ls | list)
         wt_ls "$@"
         ;;
      rm | remove)
         wt_rm "$@"
         ;;
      path)
         wt_path "$@"
         ;;
      dest)
         if [ -z "${1:-}" ]; then
            echo 'wt: usage: wt dest <branch>' >&2
            return 1
         fi
         wt_path_for "$1"
         ;;
      # A child process cannot change the directory of its parent, so `wt cd`
      # is a shell function. Fish loads one at startup and it never reaches
      # this script. Any other shell lands here.
      cd)
         echo 'wt: wt cd needs a shell function, and this shell has none.' >&2
         # shellcheck disable=SC2016  # the command substitution is for the reader to run
         echo 'wt: run this instead: cd "$(wt path <branch>)"' >&2
         return 1
         ;;
      '' | -h | --help | help)
         wt_help
         ;;
      *)
         echo "wt: unknown command '$cmd'" >&2
         wt_help
         return 1
         ;;
   esac
}

main "$@"
