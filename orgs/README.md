# Org configuration

Each directory here is a separate private repository with the configuration for one
organization. Git ignores everything in this directory except this file.

## Add an org

Clone the org repository into this directory:

```bash
git clone <org-repo-url> ~/.config/nix-config/orgs/<org>
```

The flake imports these modules from each org, if they exist:

   * `orgs/<org>/darwin/default.nix` — a nix-darwin module
   * `orgs/<org>/home/default.nix` — a home-manager module

Build with a `path:` flake reference, so that Nix sees the ignored org directories.
The `drb` and `drs` aliases do this.
