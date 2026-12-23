{
  description = "Nathan's Nix system configs, and some other useful stuff.";

  inputs = {
    # Package sets
    nixpkgs-master.url = "github:NixOS/nixpkgs/master";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Environment/system management
    darwin.url = "github:LnL7/nix-darwin";
    darwin.inputs.nixpkgs.follows = "nixpkgs-unstable";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs-unstable";

    # Flake utilities
    flake-compat = { url = "github:edolstra/flake-compat"; flake = false; };
    flake-utils.url = "github:numtide/flake-utils";

    # Browser-based inline review of agent plans and diffs. Pinned to a release tag.
    crit.url = "github:tomasz-tomczyk/crit/v0.22.0";
    crit.inputs.nixpkgs.follows = "nixpkgs-unstable";
  };

  outputs = { self, darwin, home-manager, flake-utils, ... }@inputs:
    let
      inherit (self.lib) attrValues makeOverridable optionalAttrs singleton;

      homeStateVersion = "23.05";

      # Org config lives in separate private repositories, cloned under `orgs/`
      # (for example `orgs/meps/`) and ignored by git. Import
      # `orgs/<org>/<layer>/default.nix` from each org that has one.
      orgModules = layer:
        let
          orgsDir = ./orgs;
          orgs = self.lib.optionals (builtins.pathExists orgsDir)
            (builtins.attrNames (self.lib.filterAttrs (_: type: type == "directory") (builtins.readDir orgsDir)));
          hasLayer = org: builtins.pathExists (orgsDir + "/${org}/${layer}/default.nix");
        in
        map (org: orgsDir + "/${org}/${layer}") (builtins.filter hasLayer orgs);

      nixpkgsDefaults = {
        config = {
          allowUnfree = true;
        };
        overlays = attrValues self.overlays ++ singleton (
          final: prev: (optionalAttrs (prev.stdenv.hostPlatform.system == "aarch64-darwin") {
            # Sub in x86 version of packages that don't build on Apple Silicon.
            inherit (final.pkgs-x86)
              # package
              ;
          }) // {
            # Add other overlays here if needed.
          }
        );
      };

      primaryUserDefaults = {
        username = "nduthoit";
        fullName = "Nathan Duthoit";
        email = "nathan.duthoit@gmail.com";
        nixConfigDirectory = "/Users/nduthoit/.config/nix-config";
      };
    in
    {
      # Add some additional functions to `lib`.
      lib = inputs.nixpkgs-unstable.lib.extend (_: _: {
        mkDarwinSystem = import ./lib/mkDarwinSystem.nix inputs;
        lsnix = import ./lib/lsnix.nix;
      });

      # Overlays --------------------------------------------------------------------------------{{{

      overlays = {
        # Overlays to add different versions `nixpkgs` into package set
        pkgs-master = _: prev: {
          pkgs-master = import inputs.nixpkgs-master {
            localSystem = prev.stdenv.hostPlatform.system;
            inherit (nixpkgsDefaults) config;
          };
        };
        pkgs-unstable = _: prev: {
          pkgs-unstable = import inputs.nixpkgs-unstable {
            localSystem = prev.stdenv.hostPlatform.system;
            inherit (nixpkgsDefaults) config;
          };
        };
        apple-silicon = _: prev: optionalAttrs (prev.stdenv.hostPlatform.system == "aarch64-darwin") {
          # Add access to x86 packages system is running Apple Silicon
          pkgs-x86 = import inputs.nixpkgs-unstable {
            localSystem = "x86_64-darwin";
            inherit (nixpkgsDefaults) config;
          };
        };

        # Not in nixpkgs, so take the package from the upstream flake.
        #
        # The patch stops Crit from doubling each blank line in a highlighted code fence.
        # Pierre puts a "\n" in an empty line, and Crit joins the lines with another "\n".
        # Remove the patch when the pinned release fixes `linesFromResult` in
        # web/crit-code-highlight.js.
        crit = _: prev: {
          crit = inputs.crit.packages.${prev.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
            patches = (old.patches or [ ]) ++ [ ./patches/crit-fence-blank-lines.patch ];
          });
        };
      };
      # }}}

      # Modules -------------------------------------------------------------------------------- {{{

      darwinModules = {
        # My configurations
        nduthoit-bootstrap = import ./darwin/bootstrap.nix;
        nduthoit-defaults = import ./darwin/defaults.nix;
        nduthoit-general = import ./darwin/general.nix;
        nduthoit-homebrew = import ./darwin/homebrew.nix;

        # Modules I've created
        users-primaryUser = import ./modules/darwin/users.nix;
      };

      homeManagerModules = {
        # My configurations
        nduthoit-agent-git = import ./home/agent-git.nix;
        nduthoit-agent-rules = import ./home/agent-rules.nix;
        nduthoit-claude = import ./home/claude.nix;
        nduthoit-colors = import ./home/colors.nix;
        nduthoit-config-files = import ./home/config-files.nix;
        nduthoit-fish = import ./home/fish.nix;
        nduthoit-git = import ./home/git.nix;
        nduthoit-git-aliases = import ./home/git-aliases.nix;
        nduthoit-gh-aliases = import ./home/gh-aliases.nix;
        nduthoit-ghostty = import ./home/ghostty.nix;
        nduthoit-mcp-servers = import ./home/mcp-servers.nix;
        nduthoit-packages = import ./home/packages.nix;
        nduthoit-rex = import ./home/rex.nix;
        nduthoit-starship = import ./home/starship.nix;
        nduthoit-starship-symbols = import ./home/starship-symbols.nix;
        nduthoit-worktrees = import ./home/worktrees.nix;
        nduthoit-zed = import ./home/zed.nix;

        # Modules I've created
        colors = import ./modules/home/colors;
        home-user-info = { lib, ... }: {
          options.home.user-info =
            (self.darwinModules.users-primaryUser { inherit lib; }).options.users.primaryUser;
        };
      };
      # }}}

      # System configurations ------------------------------------------------------------------ {{{

      darwinConfigurations = {
        # Minimal macOS configurations to bootstrap systems
        bootstrap-x86 = makeOverridable darwin.lib.darwinSystem {
          modules = [ ./darwin/bootstrap.nix { nixpkgs = nixpkgsDefaults // { hostPlatform = "x86_64-darwin"; }; } ];
        };
        bootstrap-arm = makeOverridable darwin.lib.darwinSystem {
          modules = [ ./darwin/bootstrap.nix { nixpkgs = nixpkgsDefaults // { hostPlatform = "aarch64-darwin"; }; } ];
        };

        # My Apple Silicon macOS laptop config
        nathan-mbp23 = makeOverridable self.lib.mkDarwinSystem (primaryUserDefaults // {
          modules = attrValues self.darwinModules
            ++ orgModules "darwin"
            ++ singleton {
            nixpkgs = nixpkgsDefaults;
            networking.computerName = "Nathan 23 💻";
            networking.hostName = "nathan-mbp23";
            networking.knownNetworkServices = [
              "Wi-Fi"
              "USB 10/100/1000 LAN"
            ];
            nix.registry.my.flake = inputs.self;
          };
          inherit homeStateVersion;
          homeModules = attrValues self.homeManagerModules
            ++ orgModules "home";
        });

        # My 2025 Apple Silicon macOS laptop config
        nathan-mbp25 = makeOverridable self.lib.mkDarwinSystem (primaryUserDefaults // {
          modules = attrValues self.darwinModules
            ++ orgModules "darwin"
            ++ singleton {
            nixpkgs = nixpkgsDefaults;
            networking.computerName = "Nathan 25 💻";
            networking.hostName = "nathan-mbp25";
            networking.knownNetworkServices = [
              "Wi-Fi"
              "USB 10/100/1000 LAN"
            ];
            # Determinate Nix installer manages the Nix daemon; disable nix-darwin's management
            nix.enable = false;
          };
          inherit homeStateVersion;
          homeModules = attrValues self.homeManagerModules
            ++ orgModules "home";
        });
      };

      # Config I use with non-NixOS Linux systems (e.g., cloud VMs etc.)
      # Build and activate on new system with:
      # `nix build .#homeConfigurations.nduthoit.activationPackage && ./result/activate`
      homeConfigurations.nduthoit = home-manager.lib.homeManagerConfiguration {
        pkgs = import inputs.nixpkgs-unstable (nixpkgsDefaults // { system = "x86_64-linux"; });
        modules = attrValues self.homeManagerModules ++ orgModules "home" ++ singleton ({ config, ... }: {
          home.username = config.home.user-info.username;
          home.homeDirectory = "/home/${config.home.username}";
          home.stateVersion = homeStateVersion;
          home.user-info = primaryUserDefaults // {
            nixConfigDirectory = "${config.home.homeDirectory}/.config/nix-config";
          };
        });
      };
      # }}}

    } // flake-utils.lib.eachDefaultSystem (system: {
      # Re-export `nixpkgs-unstable` with overlays.
      # This is handy in combination with setting `nix.registry.my.flake = inputs.self`.
      # Allows doing things like `nix run my#prefmanager -- watch --all`
      legacyPackages = import inputs.nixpkgs-unstable (nixpkgsDefaults // { inherit system; });

      # Development shells ----------------------------------------------------------------------{{{
      # Shell environments for development
      # With `nix.registry.my.flake = inputs.self`, development shells can be created by running,
      # e.g., `nix develop my#python`.
      devShells = let pkgs = self.legacyPackages.${system}; in
        {
          python = pkgs.mkShell {
            name = "python3";
            inputsFrom = attrValues {
              inherit (pkgs.pkgs-master.python310Packages) black isort ipython;
              inherit (pkgs) poetry python3 pyright;
            };
          };
        };
      # }}}
    });
}
# vim: foldmethod=marker
