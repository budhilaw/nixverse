<p align="center">
  <img src="nixverse.png" alt="nixverse" width="180">
</p>

<h1 align="center">nixverse</h1>

<p align="center">
  My Mac as code: one Nix flake that rebuilds the machine, the shell and the keys from a fresh install.
</p>

<p align="center">
  <a href="#what-is-worth-a-look">Highlights</a> ·
  <a href="#layout">Layout</a> ·
  <a href="#secrets">Secrets</a> ·
  <a href="#new-mac">New Mac</a> ·
  <a href="#dev-shells">Dev shells</a>
</p>

| Host | Hardware | OS | Output |
|------|----------|----|--------|
| `macbook-air` | MacBook Air M4 (hostname `budhilaw`) | macOS + nix-darwin + Determinate Nix | `darwinConfigurations.macbook-air` |

A new Mac goes from empty to working in one `darwin-rebuild switch`: apps,
macOS preferences, fish + starship + atuin, git identities that change with
the directory, SSH and GPG keys, encrypted DNS, and a dev shell for every
language I work in.

## What is worth a look

- **A public repository that leaks nothing.** The flake has a private half, a
  second repository that holds the encrypted keys, the work identity and the
  server aliases. This one holds the modules and options they plug into
  ([`within.ssh`](nix/modules/home/ssh.nix),
  [`within.gpg`](nix/modules/home/gpg.nix),
  [`within.claude`](nix/modules/home/claude.nix)), so nothing here names an
  employer or an address. See [Secrets](#secrets) for why the input is
  `git+file://`.
- **Secrets split by kind, not by habit.** Key files go through sops-nix + age,
  API tokens are read from Bitwarden at launch and never touch the store, and
  passphrases stay in the system agent. One key per trust domain.
- **Workarounds with the cause written down.** The sops-nix launchd agent
  races home-manager on a fresh machine
  ([`sops.nix`](nix/modules/home/sops.nix)); gpg-agent crash-loops under
  launchd ([`gpg.nix`](nix/modules/home/gpg.nix)); PlistBuddy gives up after
  about 14 commands in one call
  ([`macbook-air.nix`](nix/configurations/darwin/macbook-air.nix)). Each fix
  sits next to a comment that says what broke and why.
- **Encrypted DNS for the whole system**, not one browser: resolver → dnsmasq
  → dnscrypt-proxy with DNSSEC required ([`dns.nix`](nix/modules/darwin/dns.nix)).
- **MCP servers as pinned wrappers.** Each one is a small script with a fixed
  version. Those that need credentials read them from the password manager
  through the environment, so no token sits in a config file or in `ps`
  output.
- **One JS package manager, enforced.** `npm`, `npx` and `yarn` resolve to
  pnpm, so every project shares one content-addressed store.
- **Checked before it lands.** `nix flake check` evaluates the host and runs
  nixfmt and deadnix. On commit, gitleaks scans the staged changes and a
  second hook rejects any file or commit message that matches a deny list of
  names and addresses, which itself lives in the private half.

## Layout

```
flake.nix                       inputs
nix/default.nix                 flake-parts + ez-configs wiring, shared nixpkgs config
nix/overlays.nix                pkgs.stable (nixpkgs release branch)
nix/dev-shells.nix              nix develop ~/.config/nixverse#<name>
nix/configurations/
  darwin/macbook-air.nix        personal Mac: personal apps, MCP wrappers, iTerm2 profile
  home/budhilaw.nix             shared home profile
nix/modules/
  darwin/                       auto-imported into every darwin host
  home/                         auto-imported into the home profile
~/.config/nixverse-private      private input: home.nix, sops-encrypted secrets, .sops.yaml
```

ez-configs turns file names into outputs, imports `modules/<kind>/*` into every
host of that kind, and attaches the home profile to each host listed in
`nix/default.nix`. Anything that should only apply to one machine lives in
that machine's file under `configurations/`, including per-host home-manager
overrides via `home-manager.users.budhilaw`.

## Day to day

```sh
drs                      # Mac: sudo darwin-rebuild switch --flake ~/.config/nixverse#<this host>
flakeup                  # nix flake update (flakeup nixpkgs for one input)
flakeup private          # pick up new commits from the private half
nd go                    # enter a dev shell (see nix/dev-shells.nix for names)
nix flake check          # eval every host + run nixfmt/deadnix
```

## Secrets

Three places, by kind:

- **Key files** (SSH and GPG private keys, Host blocks with server
  addresses): [sops-nix](https://github.com/Mic92/sops-nix) + age, in the
  private repository. The age key comes from the password manager and lives at
  `~/.config/sops/age/keys.txt`; a rebuild decrypts the keys into `~/.ssh`
  and the GPG keyring. One key per trust domain.
- **API tokens** used by the MCP wrappers: Bitwarden, read at launch through
  [rbw](https://github.com/doy/rbw). Nothing is written to the store or to a
  dotfile, and a locked vault asks for the master password.
- **SSH key passphrases**: Apple's ssh-agent + Keychain.

The private input is `git+file://` on a local clone rather than `git+ssh://`,
because `sudo darwin-rebuild switch` evaluates as root, which has no SSH
agent. Only commits are visible to the flake, and only after
`flakeup private`.

## New Mac

```sh
# 0. log in as `budhilaw` (uid 501)
# 1. Determinate Nix: https://dtr.mn/determinate-nix
# 2. age key from the password manager
mkdir -p ~/.config/sops/age && $EDITOR ~/.config/sops/age/keys.txt && chmod 600 ~/.config/sops/age/keys.txt
# 3. both halves, over HTTPS (the SSH keys do not exist yet)
nix run nixpkgs#gh -- auth login
nix run nixpkgs#gh -- repo clone budhilaw/nixverse ~/.config/nixverse
nix run nixpkgs#gh -- repo clone budhilaw/nixverse-private ~/.config/nixverse-private
# 4. first switch (later ones are just `drs`)
cd ~/.config/nixverse
sudo nix run nix-darwin/nix-darwin/master#darwin-rebuild -- switch --flake .#macbook-air
# 5. Bitwarden for the MCP wrappers
rbw config set email <address> && rbw config set pinentry pinentry-mac && rbw login
```

## Dev shells

`nix/dev-shells.nix`: `go`, `budhilaw`, `hydra`
(Go); `nodejs`, `nodejs20/22/24`, `webApp`, `budhilawWeb`
(Node, from the stable branch for cache hits; pnpm is the only package
manager, see below); `playwright` (browser E2E, Chromium from nixpkgs);
`python`, `python312`,
`python313`; `rust`; `java`; `php`. `default` is for hacking on this repo and
installs the nixfmt/deadnix pre-commit hooks. Enter one with `nd <name>`.

### JavaScript: pnpm only

pnpm is the single JS package manager across the flake. Its store is
content-addressable and hardlinks packages into each `node_modules`, so a
dependency shared by ten projects is stored once rather than ten times.
`PNPM_HOME` is set per-platform in `nix/modules/home/packages.nix`
(`~/Library/pnpm` on darwin, `~/.local/share/pnpm` on Linux) and its `bin`
is on `PATH`, so `pnpm add -g` lands in the same store.

The node dev shells ship pnpm and no other package manager, and `npm`,
`npx` and `yarn` are aliased to pnpm so a stray `npm i` can't create a
duplicated tree outside the store. `pnclean` runs `pnpm store prune` to
drop packages nothing references any more.

## Acknowledgements

Started from [r17x/universe](https://github.com/r17x/universe). Built on
[nix-darwin](https://github.com/nix-darwin/nix-darwin),
[home-manager](https://github.com/nix-community/home-manager),
[flake-parts](https://github.com/hercules-ci/flake-parts),
[ez-configs](https://github.com/ehllie/ez-configs),
[sops-nix](https://github.com/Mic92/sops-nix).
