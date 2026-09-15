{ config, lib, ... }:

let
  nixConfigDirectory = config.home.user-info.nixConfigDirectory;
in

{
  # Zed is installed via the Homebrew cask in `darwin/homebrew.nix`.
  programs.zed-editor.enable = true;
  # Do not install via zed-editor
  programs.zed-editor.package = null;

  # Global user settings live in `../zed/settings.json`, symlinked to the working
  # copy rather than generated from a `/nix/store` path because Zed writes to this
  # file itself: settings changed in the UI land here, show up as git churn in this
  # repo, and get committed deliberately. Same pattern as Claude Code's settings in
  # ./claude.nix.
  #
  # This rules out `programs.zed-editor.userSettings` (and with it
  # `enableMcpIntegration`), so the `context_servers` block is authored directly in
  # the settings file. It references MCP servers through the per-user profile path,
  # which is stable across rebuilds; see ./mcp-servers.nix.
  home.activation.linkZedSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    _src="${nixConfigDirectory}/zed/settings.json"
    _dst="${config.xdg.configHome}/zed/settings.json"
    $DRY_RUN_CMD mkdir -p "$(dirname "$_dst")"
    $DRY_RUN_CMD ln -sfn "$_src" "$_dst"
  '';
}
