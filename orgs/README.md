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

## Give agents Git access to the hosts of an org

Claude Code sessions on macOS use HTTPS tokens for Git, so that they work while 1Password
is locked. In the home-manager module of the org, declare one token for each host or
project:

```nix
agentGit.tokens.acme-gitlab = {
  host = "gitlab.example.com";
  insteadOf = [ "git@gitlab.example.com:" "ssh://git@gitlab.example.com/" ];
  testRepo = "team/docs.git";
  tokenUrl = "https://gitlab.example.com/-/user_settings/personal_access_tokens";
  scopes = "read_repository, write_repository";
};
```

Start the name of the token with the name of the org, because the names of all orgs
share one list. If two orgs use the same host, add the path of the org to `insteadOf`,
for example `git@github.com:acme/`, and to `pathPrefix`, for example `acme/`.

Activate the configuration. Then store the token:

```bash
agent-git-login acme-gitlab
```

Without a name, the command lists the tokens and shows which ones are in use. The options
are in [`home/agent-git.nix`](../home/agent-git.nix).
