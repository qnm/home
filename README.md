# Home Manager Configuration

Home manager and nix-darwin configuration for personal machines.

## Bootstrapping macOS

Prerequisites:

* Determinate Nix — https://determinate.systems/
* Homebrew — https://brew.sh (nix-darwin manages casks/taps via the `homebrew` module)
* Hostname matches a `darwinConfigurations` key in `flake.nix` (e.g. `robMBP`). Check with `scutil --get LocalHostName`; set with `sudo scutil --set LocalHostName robMBP` if needed.
* Username matches `system.primaryUser` (currently `qnm`).
* GitHub auth for `git clone` (`gh auth login`, or the 1Password SSH agent).
  Every agent skill comes from the private
  [qnm/skills](https://github.com/qnm/skills), so without credentials the first
  `switch` warns and leaves `~/.claude/skills` empty instead of failing.
* 1Password desktop app → Settings → Developer: enable **"Integrate with 1Password CLI"** (and "Use the SSH agent"). Required by the `_1password-shell-plugins` wrappers for `gh`, `aws`, etc. — without it they fail with `Shell Plugins can only be used with the 1Password app integration enabled`. The toggle can get reset by 1Password updates.

Then:

```
gh repo clone qnm/home
cd home
sudo -H nix run nix-darwin/nix-darwin-26.11#darwin-rebuild -- switch --flake .#robMBP \
  --option extra-substituters "https://cache.numtide.com https://pi.cachix.org https://nix-community.cachix.org" \
  --option extra-trusted-public-keys "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g= pi.cachix.org-1:lGeoGJaZ5ZDabuRzkcD5EBTNnDM4HJ1vqeOxlWk1Flk= nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
chsh -s /run/current-system/sw/bin/fish
```

This one command builds nix-darwin, activates the config, and runs home-manager (it's wired in as a darwin module). After the first run, `darwin-rebuild` is on PATH.

## Bootstrapping Linux (standalone home-manager)

Targets the `qnm@omarchy` / `qnm@penguin` outputs in `flake.nix`, for a
non-NixOS host with the standard Nix installer (Omarchy, Crostini).

Prerequisites:

* Nix with flakes enabled — https://nixos.org/download. The official multi-user installer does not enable flakes by default:
  ```
  echo 'experimental-features = nix-command flakes' | sudo tee -a /etc/nix/nix.conf
  sudo systemctl restart nix-daemon
  ```
* Git. GitHub auth (`gh auth login`) is only needed on hosts that enable `qnm.skills.enable` (for the private [qnm/skills](https://github.com/qnm/skills) checkout); `omarchy` disables it (`qnm.skills.enable = false`).
* 1Password desktop app → Settings → Developer: enable **"Integrate with 1Password CLI"**, as on macOS. Needed by the `_1password-shell-plugins` wrappers for `gh`, `cargo`, `wrangler`, etc.

Then (keep the checkout at `~/Developer/qnm/home` — several modules use `mkOutOfStoreSymlink` to that path):

```
mkdir -p ~/Developer/qnm
git clone https://github.com/qnm/home.git ~/Developer/qnm/home
cd ~/Developer/qnm/home
sudo ./setup-nix-caches.sh
nix run .#home-manager -- build --flake .#"qnm@omarchy"
nix run .#home-manager -- switch -b backup --flake .#"qnm@omarchy"
```

On `omarchy` (Omarchy 4.6.x):

* [omarchy.nix](omarchy.nix) keeps Omarchy's bash layer (`/usr/share/omarchy/default/bash/env-bootstrap` + `default/bash/rc`) and system `mise` (`/usr/bin/mise`, `package = null`, `mutableSettings = true` writing to `~/.config/mise/conf.d/50-home-manager.toml`). Activation runs `mise install` without pruning.
* Work config (`work.nix`, work `pi` packages, work Claude plugins/marketplaces, `workorg`, and `qnm/skills`) is excluded. Do not create `~/.config/work-org`.
* If an existing `~/.claude/CLAUDE.md` symlink (from Omarchy's template) blocks activation, move it aside first (`mv ~/.claude/CLAUDE.md ~/.claude/CLAUDE.md.backup`).
* Run `pi-deepinfra-key` from a desktop terminal to populate `~/.config/pi/deepinfra.key` from 1Password (`pkexec` + 1Password approval prompt).

`.#home-manager` is an `apps` output pinned to the flake's `home-manager`
input (`release-26.11`, matching `nixpkgs`), so the switch does not pull
`home-manager/master` or its own nixpkgs. Always pass `--flake .#<host>`:
the CLI is a driver, the modules still come from the flake.

`setup-nix-caches.sh` is the Linux counterpart to the `/etc/nix/nix.custom.conf`
block in [darwin/base.nix](darwin/base.nix): it adds the numtide cache to the
system Nix config and restarts the daemon. It must run as root — see
[Binary caches](#binary-caches).

## Binary caches

`claude-code` and `wrap-buddy` come from [cache.numtide.com](https://cache.numtide.com), `pi` from [pi.cachix.org](https://pi.cachix.org), and bun2nix's Bun toolchain from [nix-community.cachix.org](https://nix-community.cachix.org). None are in cache.nixos.org, so without these caches those packages build from source, which needs a reachable `codeload.github.com` and fails when that is not.

* **macOS:** [darwin/base.nix](darwin/base.nix) declares the caches in `/etc/nix/nix.custom.conf`, which Determinate's `nix.conf` includes. Put substituters there, not in `nix.conf` — Determinate overwrites that file. The `--option extra-substituters` flags in the first bootstrap command are only needed before that file exists.
* **Linux:** run `sudo ./setup-nix-caches.sh` once. It writes the same substituters and keys to `/etc/nix/nix.conf` (or `nix.custom.conf` under Determinate) and restarts `nix-daemon`.

Either way the cache must be system-wide: `trusted-users` is `root`, and an untrusted user's substituter (including one from a flake's `nixConfig`) is ignored.

Two rules keep the caches working:

* Never add `inputs.nixpkgs.follows` to `llm-agents-nix`. It rebases them off the nixpkgs their CI built against, which changes the store hash and misses the cache every time.
* If a rebuild aborts with `Unexpected files in /etc`, Determinate rewrote `nix.custom.conf`. Run `shasum -a 256 /etc/nix/nix.custom.conf` and add the hash to `knownSha256Hashes` in [darwin/base.nix](darwin/base.nix).

## Skills

Agent skills live entirely in the private
[qnm/skills](https://github.com/qnm/skills), which vendors each upstream as a
git submodule, carries the manifest of what installs under which name, and
carries the local edits as patches. Nothing is vendored here: this repository
is public.

[skills.nix](skills.nix) holds no list of skills. It guarantees that checkout
and its submodules are in place, then runs `skills-patch`, which applies the
patches and writes `~/.claude/skills` from the manifest. pi is pointed at the
same directory and discovers them at run time.

So adding, renaming, patching or removing a skill is a change to that repo and
a `skills-patch link`, never a rebuild. `darwin-rebuild` is only needed if
`skills.nix` itself changes. See that repo's `update-skills` and
`patch-a-skill` skills for the procedures.

Hosts that should not pull `qnm/skills` can set `qnm.skills.enable = false`
(used by [omarchy.nix](omarchy.nix)).

`skills-patch` verbs: `status`, `link` to rewrite the symlinks, `apply` to
replay patches, `capture` to compile local edits back into patches, `reset` to
discard them.

A submodule with uncaptured edits is reported and left alone rather than being
reset, and a repo that cannot be fetched warns instead of failing the rebuild.

## Work org

The name of the GitHub org for work repos is not in this repository. The work
folder is `~/Developer/<org>`, and the git config, the Claude Code settings and
the token hook all look the org up with `workorg`. This only applies on
darwin/work hosts — do not create `~/.config/work-org` on `omarchy`.

Before the first switch, add it on each machine, replacing `<org>`:

```
mkdir -p ~/.config && echo <org> > ~/.config/work-org
```

On macOS, you can move it to the Keychain after the first switch. Paste the org
when it prompts:

```
fnox set --global GH_WORK_ORG && rm ~/.config/work-org
```

fnox wins over the file. After you change the org, switch again.

## Secrets

[fnox](https://fnox.jdx.dev) reads secrets from the Keychain on macOS, or the desktop keyring on Linux.
[fnox/config.toml](fnox/config.toml) lists their names, never their values. It is
linked from `~/Developer/qnm/home`, so keep this repo there.

To set a secret, run this and paste the value when it prompts:

```
fnox set --global <NAME>
```

After a fnox upgrade, macOS may ask to allow fnox again. Choose **Always Allow**.

### Move an existing Mac to fnox

Do this once, after you switch and before you start a new Claude session:

```
security find-generic-password -s claude-gh-work-org -w | fnox set --global GH_WORK_ORG
security find-generic-password -s claude-gh-token -w | fnox set --global GH_TOKEN_PERSONAL
security find-generic-password -s claude-gh-token-work -w | fnox set --global GH_TOKEN_WORK
```

## GitHub tokens for Claude Code

The session-start hook in [ghtoken/ghtoken.sh](ghtoken/ghtoken.sh) reads
`GH_TOKEN` from fnox. It asks 1Password only when fnox has no token. fnox holds a
copy, so when you rotate a token in 1Password, update fnox too. Until you do, the
hook keeps using the old token.

Run the command for the token you rotated:

```
fnox set --global GH_TOKEN_PERSONAL
fnox set --global GH_TOKEN_WORK
```

`GH_TOKEN_WORK` is for repos in the work folder. `GH_TOKEN_PERSONAL` is for all
others. Then start a new Claude session, because open sessions keep the token
they started with.

## Blood

[blood.nix](blood.nix) installs [Blood](https://github.com/anomalyco/blood) into
`~/.blood` when it is missing. Upgrade it with `blood update`, not with a switch.
`lld` provides `wasm-ld` for WebAssembly builds.
macOS needs the Xcode Command Line Tools. Linux needs Clang 16 or later from the
system.

## Git hooks

The `nixfmt` job in [.github/workflows/checks.yml](.github/workflows/checks.yml)
checks every tracked `*.nix` file, and a push that misses formatting goes red.
`hooks/pre-commit` mirrors that check and fixes it before the commit lands:
unformatted tracked files are rewritten with `nixfmt` (the profile build from
`nixpkgs`, same 1.x line CI runs), and any that were staged are re-staged.

Enable it once per clone:

```
git config core.hooksPath hooks
```

If a file in the commit has other unstaged edits, the hook refuses to re-stage
it and tells you to stage the formatting yourself, rather than sweeping
unrelated hunks into the commit. `git commit --no-verify` skips the hook.
