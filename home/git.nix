{ config, pkgs, ... }:

{
  # Git
  # https://rycee.gitlab.io/home-manager/options.html#opt-programs.git.enable
  # Aliases config in ./configs/git-aliases.nix
  programs.git.enable = true;

  programs.git.settings = {
    diff.colorMoved = "default";
    pull.rebase = true;
    core.editor = "vim -f";
    commit.gpgsign = true;
    advice.defaultBranchName = false;

    # Store the link between a worktree and its clone as a relative path, so
    # that a whole tree of worktrees survives a move of its parent directory.
    # Needs git 2.48 or later.
    worktree.useRelativePaths = true;
  };

  # Sign commits with an SSH key. On macOS, 1Password holds the key and signs.
  # On Linux (the cloud dev machine), the machine's own key signs, through the
  # default signer, `ssh-keygen`. `gh auth login` creates that key.
  programs.git.signing = {
    format = "ssh";
  } // (if pkgs.stdenv.hostPlatform.isDarwin then {
    key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILVRZRGT9vmdx4jN9vVsKfdTZHF4TWx9eo5lqetrnfAn";
    signer = "/Applications/1Password.app/Contents/MacOS/op-ssh-sign";
  } else {
    key = "${config.home.homeDirectory}/.ssh/id_ed25519.pub";
  });

  programs.git.ignores = [
    ".DS_Store"
    "myscripts/*"
    ".direnv/"
    ".claude/settings.local.json"
  ];

  programs.git.settings.user.email = config.home.user-info.email;
  programs.git.settings.user.name = config.home.user-info.fullName;

  # Enhanced diffs
  programs.delta.enable = true;
  programs.delta.enableGitIntegration = true;


  # GitHub CLI
  # https://rycee.gitlab.io/home-manager/options.html#opt-programs.gh.enable
  # Aliases config in ./gh-aliases.nix
  programs.gh.enable = true;
  programs.gh.settings.git_protocol = "ssh";
}
