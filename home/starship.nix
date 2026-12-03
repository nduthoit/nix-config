{ lib, ... }:
let
  # The default Starship formats of the modules that start with "via ", without that word.
  # The prompt then shows only the icon and the version, for example " v24.19.0".
  #
  # These formats replace the defaults, so they do not get later changes to the defaults.
  # To compare them, run `starship print-config --default`.
  formatsWithoutVia = {
    "[$symbol($version )]($style)" = [
      "bun" "cmake" "cobol" "crystal" "daml" "dart" "deno" "elm" "erlang" "fennel" "gleam"
      "golang" "gradle" "haskell" "haxe" "helm" "java" "julia" "kotlin" "lua" "maven" "nim"
      "nodejs" "odin" "opa" "perl" "php" "purescript" "quarto" "red" "rlang" "ruby" "rust"
      "scala" "swift" "typst" "vagrant" "vlang" "xmake" "zig"
    ];
    "[$symbol($version(-$name) )]($style)" = [ "c" "cpp" "fortran" ];
    "[$symbol$environment]($style) " = [ "conda" "spack" ];
    "[$symbol$context]($style) " = [ "docker_context" ];
    "[$symbol($version )(🎯 $tfm )]($style)" = [ "dotnet" ];
    "[$symbol($version \\(OTP $otp_version\\) )]($style)" = [ "elixir" ];
    "[$symbol]($style) " = [ "guix_shell" ];
    "[$symbol$project]($style) " = [ "meson" ];
    "[$symbol($version )(\\($switch_indicator$switch_name\\) )]($style)" = [ "ocaml" ];
    "[$symbol($version )(\\($environment\\) )]($style)" = [ "pixi" ];
    "[$symbol($username@)$stack]($style) " = [ "pulumi" ];
    "[\${symbol}\${pyenv_prefix}(\${version} )(\\($virtualenv\\) )]($style)" = [ "python" ];
    "[$symbol($version-$vm_version )]($style)" = [ "raku" ];
    "[$symbol($version)]($style)" = [ "solidity" ];
    "[$symbol$workspace]($style) " = [ "terraform" ];
    # Show only the Nix icon. The default adds "impure (nix-shell-env)" for each direnv shell.
    "[$symbol]($style)" = [ "nix_shell" ];
  };
in
{
  # Starship Prompt
  # https://rycee.gitlab.io/home-manager/options.html#opt-programs.starship.enable
  programs.starship.enable = true;

  programs.starship.enableFishIntegration = true;

  # Replace each earlier prompt in the scrollback with the prompt character only.
  programs.starship.enableTransience = true;
  # The default replacement is a green "❯", also after a failed command. The character module
  # uses the exit status that fish gives, so the character is red after an error.
  programs.fish.functions.starship_transient_prompt_func = "starship module character $argv";

  programs.starship.settings = lib.mkMerge (
    lib.mapAttrsToList (format: modules: lib.genAttrs modules (_: { inherit format; })) formatsWithoutVia
    ++ [
      {
        # See docs here: https://starship.rs/config/
        # Symbols config configured ./starship-symbols.nix.

        command_timeout = 2000;
        # Put the worktree module right after the directory. $all adds the other modules in
        # their default order.
        format = "$directory\${custom.worktree}$all";
        directory.fish_style_pwd_dir_length = 1; # turn on fish directory truncation
        directory.truncation_length = 2; # number of directories not to truncate
        # Inside a repository, dim the abbreviated path before the repository root, so that the
        # repository name stands out.
        directory.before_repo_root_style = "dimmed cyan";
        directory.repo_root_style = "bold cyan";

        # In a linked git worktree, show the name of the main repository. The worktree folder is
        # named after the branch, so the directory module alone does not show the repository.
        # Starship shows a custom module when `when` succeeds, also if `command` prints nothing.
        custom.worktree = {
          description = "The main repository of a linked git worktree";
          when = ''git rev-parse --path-format=absolute --git-dir --git-common-dir | { read -r dir; read -r common; [ "$dir" != "$common" ]; }'';
          command = ''basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"'';
          require_repo = true;
          shell = [ "sh" ]; # sh starts faster than fish, the default
          symbol = " "; # nf-oct-repo
          style = "bold cyan";
          format = "of [$symbol$output]($style) ";
        };
        # hostname.style = "bold green"; # don't like the default
        memory_usage.disabled = true; # because it includes cached memory it's reported as full a lot
        shlvl.disabled = true;
        # username.style_user = "bold blue"; # don't like the default
      }
    ]
  );
}
