{ pkgs, ... }:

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

  # The worktree layout rule, agents/rules/worktree-layout.md, is linked into each
  # agent's rules/ directory by ./agent-rules.nix.
}
