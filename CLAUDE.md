# nixverse

One flake for one machine: `macbook-air` (personal, hostname `budhilaw`).
The homelab runs Ubuntu and is not managed here.
Keys, the work identity and server aliases live in the private half,
`~/.config/nixverse-private` (flake input `private`).
Read `README.md` for the layout and runbooks before changing anything.

## Rules

- Never add `Co-Authored-By`, "Generated with", or any AI attribution to
  commits, PRs, or files. Plain conventional-commit messages only
  (`feat:`, `fix:`, `docs:`, `chore:`, `refactor:`), subject under 72 chars.
- Never push, force-push, rewrite history, or merge to `main` unless asked in
  that message. Commit only when asked.
- Never decrypt, print, or paste anything from `secrets/*.yaml` in the
  private half. The `*.example` files show the shape; edit real values only
  via `sops`.
- This repository is public. Employer and client names, server addresses,
  internal hostnames and non-personal email addresses go in the private half,
  never here, not even in comments or commit messages. The pre-commit and
  commit-msg hooks enforce this from `deny-list.txt` in the private half;
  never bypass them with `--no-verify`, and add new names to that list.
- Never run `darwin-rebuild switch`; it needs sudo
  and changes the live machine. `darwin-rebuild build` and `nix eval` are fine.
- Do not add flake inputs or Homebrew casks without being asked.

## Verify before you say it works

```sh
nix flake check --option eval-cache false    # all hosts + nixfmt + deadnix
nix eval --raw .#darwinConfigurations.macbook-air.config.system.build.toplevel.drvPath
```

New files must be `git add`ed before the flake can see them. Run `nixfmt` on
every `.nix` file you touch. `nix flake check --no-build` gives false errors
here; use the form above.

## Where things go

- `nix/modules/{darwin,home}/` is auto-imported into every host of
  that kind. Anything shared goes here.
- `nix/configurations/darwin/<host>.nix` holds what is
  true for one machine only: hostname, personal apps, per-host
  home-manager overrides via `home-manager.users.budhilaw`.
- `~/.config/nixverse-private/home.nix` holds which keys the machine carries,
  SSH host aliases, the work git identity and per-tree Claude accounts. The
  flake only sees commits there, after `nix flake update private`.
- API tokens for wrappers come from Bitwarden via `rbw get`, not the
  Keychain and not sops.
- `nix/configurations/home/budhilaw.nix` is the shared home profile.
- Homebrew: `modules/darwin/homebrew.nix` is the base set every Mac gets;
  personal apps go in `macbook-air.nix`. Cleanup is `zap`, so a
  cask dropped from a host's lists is uninstalled there with its data.
- Custom options live under `within.*` (`within.gpg`, `within.ssh`,
  `within.claude`, `within.dev.enable`, `within.host`). Add new ones there, not at top level.
- `pkgs.stable` is the release branch overlay; use it for toolchains that
  need cache hits (node, k6), unstable for everything else.
- Dev shells are in `nix/dev-shells.nix`; keep the README list in sync.

## Gotchas

- The Air's hostname is `budhilaw`, not `macbook-air`; `within.host` bridges
  that for the `drs` alias.
- SSH auth goes through Apple's ssh-agent and Keychain, not gpg-agent.
  Do not add a gpg-agent launchd job; it crash-loops.
- The homelab stays on Ubuntu with docker-compose. Its NixOS config was
  removed on purpose; do not bring it back or propose a migration.
- macOS PlistBuddy aborts past ~14 `-c` flags in one call; the iTerm2 block
  in `macbook-air.nix` works around it.
- Determinate Nix owns the daemon on macOS; nix settings go through the
  `determinate` module, not `nix.settings`.
