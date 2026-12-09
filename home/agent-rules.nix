{ config, lib, ... }:

let
  rulesDirectory = "${config.home.user-info.nixConfigDirectory}/agents/rules";

  # Agent tools that read rules from a `rules/` directory.
  ruleDestinations = [
    "$HOME/.agents"
    "$HOME/.claude"
  ];
in

{
  # Symlink each rule in agents/rules/ into each agent's rules/ directory. The links
  # point at the working copy, so an edit takes effect without a rebuild. The glob runs
  # at activation time, so a new rule only needs a switch, not a change here.
  #
  # Org repositories link their own rules into the same directories, so only links
  # that point into agents/rules/ are removed when their target is gone.
  home.activation.linkAgentRules = lib.hm.dag.entryAfter [ "writeBoundary" ]
    (lib.concatStringsSep "\n" (map (dest: ''
      $DRY_RUN_CMD mkdir -p "${dest}/rules"
      for _rule in "${rulesDirectory}"/*.md; do
        [ ! -f "$_rule" ] && continue
        $DRY_RUN_CMD ln -sfn "$_rule" "${dest}/rules/$(basename "$_rule")"
      done
      for _link in "${dest}/rules"/*.md; do
        [ -L "$_link" ] || continue
        case "$(readlink "$_link")" in
          "${rulesDirectory}"/*) [ -e "$_link" ] || $DRY_RUN_CMD rm "$_link" ;;
        esac
      done
    '') ruleDestinations));
}
