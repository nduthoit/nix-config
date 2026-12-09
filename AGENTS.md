<!--
   Claude Code reads this file as project instructions only when no CLAUDE.md exists in
   this directory or above it. Do not add a CLAUDE.md here: Claude Code would then read
   the CLAUDE.md and ignore this file.
-->

# nix-config

## Build with a `path:` flake reference

Always build this flake with the `path:` prefix:

```bash
darwin-rebuild build --flake path:$HOME/.config/nix-config
```

Do not use `--flake .`. Without the prefix, Nix reads the flake as `git+file://` and sees
only the files that git tracks. The org configuration lives in separate repositories under
`orgs/<org>/`, which `.gitignore` excludes. Under `git+file://`, the `orgModules` helper in
`flake.nix` finds no org directories. The build succeeds, but every org module is missing,
and nothing reports an error.

## Check that the org modules loaded

After a build, list the home-manager activation scripts of this machine, and check that
the org scripts are in the list:

```bash
nix eval --json \
   "path:$HOME/.config/nix-config#darwinConfigurations.$(scutil --get LocalHostName).config.home-manager.users.$USER.home.activation" \
   --apply builtins.attrNames
```

## Do not activate the configuration

Do not run `sudo`, `drs`, or `darwin-rebuild switch`. The user activates the configuration.
A switch changes the system and home state, and `sudo` can show a Touch ID prompt.

Build and check the result. Then give the user the command to run, for example `! drs`,
so that the output shows in the session.
