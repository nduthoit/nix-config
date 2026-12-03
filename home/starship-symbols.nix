{ lib, ... }:
let
  inherit (lib) mkDefault;
in
{
  # Use the Nerd Font icons that ship with Starship. Starship keeps this preset in sync with
  # Nerd Fonts v3. The hand-written list that was here used v2 code points, and v3 removed
  # many of them, for example the Node.js icon.
  programs.starship.presets = mkDefault [ "nerd-font-symbols" ];

  # Git status: the default Starship symbols, each followed by a count. The Nerd Font icons
  # were too large next to the text, for example the question mark for untracked files.
  # Unlike the default format, the format has no brackets around the status.
  programs.starship.settings.git_status = {
    format = mkDefault "([$all_status$ahead_behind]($style) )";
    conflicted = mkDefault "=\${count}";
    ahead = mkDefault "⇡\${count}";
    behind = mkDefault "⇣\${count}";
    diverged = mkDefault "⇕⇡\${ahead_count}⇣\${behind_count}";
    untracked = mkDefault "?\${count}";
    stashed = mkDefault "\\$\${count}";
    modified = mkDefault "!\${count}";
    staged = mkDefault "+\${count}";
    renamed = mkDefault "»\${count}";
    deleted = mkDefault "✘\${count}";
  };
}
