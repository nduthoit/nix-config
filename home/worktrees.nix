{ config, lib, pkgs, ... }:

let
  nixConfigDirectory = config.home.user-info.nixConfigDirectory;

  # Agent tools that read rules from a `rules/` directory.
  ruleDestinations = [
    "$HOME/.agents"
    "$HOME/.claude"
  ];
in

{
  # `wt` manages git worktrees under ~/Code/worktrees/. It is a standalone bash
  # script rather than a shell function so that non-fish tools (Claude Code,
  # npm scripts, editors) can call it too. It is kept as a real file rather
  # than a nix string for editor tooling; writeShellApplication runs shellcheck
  # on it at build time.
  #
  # runtimeInputs stays empty on purpose: git and npm must resolve from the
  # caller's PATH (for example, the repo's dev shell provides npm).
  home.packages = [
    (pkgs.writeShellApplication {
      name = "wt";
      text = builtins.readFile ./wt.sh;
    })
  ];

  # `wt cd <branch>` changes the directory of the shell itself. A child
  # process cannot do that, so this function handles `cd` and passes every
  # other subcommand through to the script above.
  programs.fish.functions.wt = {
    description = "git worktree helper";
    body = ''
      if test (count $argv) -gt 0 -a "$argv[1]" = cd
         if test (count $argv) -lt 2
            echo 'wt: usage: wt cd <branch>' >&2
            return 1
         end

         set -l dest (command wt path $argv[2..])

         # wt path already explained the failure on stderr.
         if test -z "$dest"
            return 1
         end

         cd $dest
      else
         command wt $argv
      end
    '';
  };

  # Symlink the worktree layout rule into each agent's rules/ directory. The link
  # points at the working copy, so an edit takes effect without a rebuild.
  home.activation.linkWorktreeRule = lib.hm.dag.entryAfter [ "writeBoundary" ]
    (lib.concatStringsSep "\n" (map (dest: ''
      $DRY_RUN_CMD mkdir -p "${dest}/rules"
      $DRY_RUN_CMD ln -sfn "${nixConfigDirectory}/agents/rules/worktree-layout.md" \
        "${dest}/rules/worktree-layout.md"
    '') ruleDestinations));
}
