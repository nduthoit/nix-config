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

  # Symlink the worktree layout rule into each agent's rules/ directory. The link
  # points at the working copy, so an edit takes effect without a rebuild.
  home.activation.linkWorktreeRule = lib.hm.dag.entryAfter [ "writeBoundary" ]
    (lib.concatStringsSep "\n" (map (dest: ''
      $DRY_RUN_CMD mkdir -p "${dest}/rules"
      $DRY_RUN_CMD ln -sfn "${nixConfigDirectory}/agents/rules/worktree-layout.md" \
        "${dest}/rules/worktree-layout.md"
    '') ruleDestinations));
}
