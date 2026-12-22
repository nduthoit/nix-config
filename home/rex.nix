{ config, lib, ... }:

let
  nixConfigDirectory = config.home.user-info.nixConfigDirectory;
in

{
  # The Rex config lives in `../rex/init.lua`, symlinked to the working copy rather
  # than generated from a `/nix/store` path, so that edits take effect without a
  # rebuild and changes show up as git churn in this repo. Same pattern as Zed's
  # settings in ./zed.nix.
  home.activation.linkRexConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    _src="${nixConfigDirectory}/rex/init.lua"
    _dst="${config.xdg.configHome}/rex/init.lua"
    $DRY_RUN_CMD mkdir -p "$(dirname "$_dst")"
    $DRY_RUN_CMD ln -sfn "$_src" "$_dst"
  '';
}
