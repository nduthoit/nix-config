{ config, lib, pkgs, ... }:

# HTTPS access to Git hosts for Claude Code sessions on macOS, so that a push or a pull
# works while 1Password is locked. An org module declares its tokens:
#
#   agentGit.tokens.acme-gitlab = {
#     host = "gitlab.example.com";
#     insteadOf = [ "git@gitlab.example.com:" "ssh://git@gitlab.example.com/" ];
#     testRepo = "team/docs.git";
#     tokenUrl = "https://gitlab.example.com/-/user_settings/personal_access_tokens";
#     scopes = "read_repository, write_repository";
#   };
#
# Each token gets a file with Git rules. The rules put the name of the token in the URL
# as the user name, and ../claude/agent-git-credential.sh uses that name to find the
# token. Two orgs can thus use different tokens on one host. If more than one `insteadOf`
# matches a URL, git uses the longest one, so `git@github.com:acme/` wins over the
# `git@github.com:` rule in ../claude/agent.gitconfig.
#
# The rules have no effect until `agent-git-login <name>` stores a token that works.

let
  inherit (lib) mkOption types;

  cfg = config.agentGit;

  rulesDir = "${config.xdg.configHome}/git/agent";

  gitRules = name: token: lib.generators.toGitINI {
    url."https://${name}@${token.host}/${token.pathPrefix}".insteadOf = token.insteadOf;
    # The empty value removes the default helper, which would store a copy of the token.
    credential."https://${name}@${token.host}".helper = [
      ""
      "!~/.config/nix-config/claude/agent-git-credential.sh"
    ];
  };

  loginCase = name: token: ''
    ${name})
      host=${lib.escapeShellArg token.host}
      test_url=${lib.escapeShellArg "https://${name}@${token.host}/${token.pathPrefix}${token.testRepo}"}
      token_url=${lib.escapeShellArg token.tokenUrl}
      scopes=${lib.escapeShellArg token.scopes}
      ;;
  '';

  agentGitLogin = pkgs.writeShellApplication {
    name = "agent-git-login";
    runtimeInputs = [ pkgs.git ];
    text = ''
      hosts_file="${config.xdg.configHome}/git/agent-hosts.gitconfig"

      is_enabled() {
        git config --file "$hosts_file" --get-all --fixed-value include.path \
          "${rulesDir}/$1.gitconfig" >/dev/null 2>&1
      }

      name="''${1:-}"
      case "$name" in
        ${lib.concatStrings (lib.mapAttrsToList loginCase cfg.tokens)}
        *)
          echo "Usage: agent-git-login <name>" >&2
          for known in ${toString (lib.attrNames cfg.tokens)}; do
            if is_enabled "$known"; then state="HTTPS"; else state="SSH, no token"; fi
            echo "   $known ($state)" >&2
          done
          exit 1
          ;;
      esac

      echo "Create a token at $token_url"
      echo "Scopes: $scopes"

      read -rsp "Paste the token (hidden), then press Enter: " token
      echo
      if ! [[ "$token" =~ ^[A-Za-z0-9._-]+$ ]]; then
        echo "The token is empty or contains a character that is not valid." >&2
        exit 1
      fi

      # `security -i` reads the command from stdin, so that the token is not in the process
      # list. It does not report a failure, so read the token back. `security` can also ask
      # for the token itself, but it always asks twice.
      printf 'add-generic-password -U -s "agent-git:%s" -a "%s" -w "%s"\n' "$host" "$name" "$token" \
        | /usr/bin/security -i
      stored=$(/usr/bin/security find-generic-password -s "agent-git:$host" -a "$name" -w || true)
      if [ "$stored" != "$token" ]; then
        echo "The Keychain did not store the token." >&2
        exit 1
      fi

      rules="${rulesDir}/$name.gitconfig"
      if ! GIT_TERMINAL_PROMPT=0 git -c include.path="$rules" ls-remote "$test_url" HEAD; then
        echo "The sign-in to $host failed. Create a new token and run this command again." >&2
        exit 1
      fi

      if ! is_enabled "$name"; then
        git config --file "$hosts_file" --add include.path "$rules"
      fi
      echo "Agent sessions now use HTTPS for $name."
    '';
  };
in

{
  options.agentGit.tokens = mkOption {
    default = { };
    description = "Tokens that agent sessions use for Git over HTTPS.";
    type = types.attrsOf (types.submodule {
      options = {
        host = mkOption {
          type = types.str;
          description = "Host name of the HTTPS URL.";
        };
        pathPrefix = mkOption {
          type = types.str;
          default = "";
          description = "Path after the host that replaces `insteadOf`. Ends with a slash.";
        };
        insteadOf = mkOption {
          type = types.nonEmptyListOf types.str;
          description = "URL prefixes to replace.";
        };
        testRepo = mkOption {
          type = types.str;
          description = "Repository, relative to `pathPrefix`, that tests the token.";
        };
        tokenUrl = mkOption {
          type = types.str;
          description = "Page where the user creates the token.";
        };
        scopes = mkOption {
          type = types.str;
          description = "Scopes that the token needs.";
        };
      };
    });
  };

  config = {
    assertions = lib.mapAttrsToList (name: _: {
      assertion = builtins.match "[a-z0-9-]+" name != null;
      message = "agentGit.tokens.${name}: use only a-z, 0-9 and `-`, because the name is a part of a URL.";
    }) cfg.tokens;

    home.packages = lib.mkIf (pkgs.stdenv.hostPlatform.isDarwin && cfg.tokens != { }) [ agentGitLogin ];

    xdg.configFile = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
      lib.mapAttrs' (name: token: lib.nameValuePair "git/agent/${name}.gitconfig" {
        text = gitRules name token;
      }) cfg.tokens
    );
  };
}
