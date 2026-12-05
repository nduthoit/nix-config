{ config, lib, pkgs, ... }:

let
  # Claude Code stores user-scope MCP servers under the top-level `mcpServers`
  # key of ~/.claude.json. Claude owns that file (chat history, per-project
  # state), so merge our entries in rather than generating it.
  claudeConfig = "${config.home.homeDirectory}/.claude.json";

  serversJSON = builtins.toJSON config.programs.mcp.servers;
in

{
  # Shared MCP server set. Home Manager writes it to `~/.config/mcp/mcp.json`.
  # Zed's `context_servers` block is authored in `../zed/settings.json` with the
  # same profile-path commands; see ./zed.nix for why it is not generated.
  # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.mcp.enable
  programs.mcp.enable = true;

  # Installed into the per-user profile so the servers have a stable absolute
  # path that does not change across rebuilds, which hand-authored configs like
  # Zed's settings.json can reference without going stale on every nixpkgs bump.
  home.packages = [ pkgs.mcp-server-git ];

  programs.mcp.servers = {
    # Official git MCP server from modelcontextprotocol/servers.
    # Referenced by absolute profile path so GUI-launched clients work without
    # the nix profile on their PATH. No `--repository` flag: every tool takes a
    # `repo_path` argument, so one instance serves all repos.
    git = {
      command = "${config.home.profileDirectory}/bin/mcp-server-git";
      args = [ ];
    };

    # Things 3 MCP server (https://github.com/ebowman/mcp-server-things).
    # Not in nixpkgs, so `uvx` (from the nix-installed `uv`) fetches it from PyPI
    # on first launch. The version pin covers only this package: its dependencies
    # resolve within their declared ranges. `only-managed` makes uv use its own
    # Python, whose path does not change across rebuilds.
    #
    # Reads go through ThingsReadHelper.app, a sandboxed helper that opens the
    # Things database read-only from a bookmark, so the interpreter does not need
    # Full Disk Access. The helper is not in the PyPI package and is not built by
    # Nix: its ad-hoc signature changes with every build, and a new signature can
    # make the saved bookmark stale. Build it by hand from the tag that matches the
    # pin above, then select the database once:
    #
    #   cd ~/Code/repositories/github.com/ebowman/mcp-server-things
    #   git checkout v1.13.0
    #   THINGS_MCP_SCOPED_BUILD_DIR="$HOME/Applications" sh native/build.sh
    #   open -n -W ~/Applications/ThingsReadHelper.app --args select
    #
    # In the picker, open the `ThingsData-*` folder first and select the
    # `Things Database.thingsdatabase` bundle inside it. The item with the same
    # name at the container root is a 322-byte placeholder, and the helper
    # refuses it with `wrong_bundle_selected`.
    #
    # If the app is missing, every read fails. Writes use AppleScript, so macOS
    # asks for Automation permission on the first write. The checklist tools also
    # need the Things auth token in `~/.things-auth`: the helper does not read
    # `TMSettings`, so the server cannot get the token from the database.
    # `doctor` (same uvx args, same env) checks all of these.
    things = {
      command = "${config.home.profileDirectory}/bin/uvx";
      args = [
        "--python-preference"
        "only-managed"
        "--python"
        "3.12"
        "mcp-server-things@1.13.0"
      ];
      env.THINGS_MCP_SCOPED_HELPER_APP = "${config.home.homeDirectory}/Applications/ThingsReadHelper.app";
    };
  };

  # Home Manager's `programs.claude-code` module can't be used here: it wires MCP by
  # wrapping a nix-installed `claude-code` package, but Claude Code comes from the
  # Homebrew cask. Merge the servers into its config with `jq` instead.
  home.activation.registerClaudeMCPServers = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    _config="${claudeConfig}"

    if [ -n "$DRY_RUN_CMD" ]; then
      echo "mcp: would merge MCP servers into $_config"
    else
      _tmp="$_config.nix-tmp"

      if [ ! -e "$_config" ]; then
        install -m 600 /dev/null "$_config"
        echo '{}' > "$_config"
      fi

      # Nix-declared servers win on a name collision; servers added by hand under
      # other names are preserved.
      if ${lib.getExe pkgs.jq} --argjson servers ${lib.escapeShellArg serversJSON} \
           '.mcpServers = ((.mcpServers // {}) + $servers)' "$_config" > "$_tmp"; then
        mv "$_tmp" "$_config"
        chmod 600 "$_config"
        echo "mcp: registered MCP servers in $_config"
      else
        rm -f "$_tmp"
        echo "mcp: could not update $_config -- is it valid JSON?" >&2
      fi
    fi
  '';
}
