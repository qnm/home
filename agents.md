This repo is public. Before you track a file that was private or untracked, read it for work text (Amber names, internal URLs, customer detail) and raise anything you find before the commit.

# Package Management

Three package sources, in order of preference: home-manager (nix) > nix-darwin > Homebrew.

## 1. Home-Manager (Nixpkgs) — preferred

**Simple packages** (`home.packages`):
- `home.nix` — core/shared packages, with platform-specific lists via `lib.optionals isDarwin/isLinux`
- `work.nix` — work-related packages (zoom-us, slack, awscli2, etc.)
- `user.nix` — personal packages (deno, fonts, etc.; Linux-only: vscode, flatpak)

**Programs with config** (`programs.*`):
- `programs.nix` — ghostty, direnv, ripgrep, mergiraf, difftastic
- `user.nix` — vscode, gh, bash, neovim, git, starship
- `shell.nix` — 1password-shell-plugins, zsh, fish

## 2. Nix-Darwin (macOS system-level)

- `darwin/base.nix` — system packages and Homebrew module config
- `darwin/work.nix` — work-specific Homebrew brews and casks

## 3. Homebrew (via nix-darwin's homebrew module)

Used for macOS apps not well-supported by nixpkgs (e.g., `aws-vpn-client` cask in `darwin/work.nix`). Declared in nix files but installed by brew.

Switching runs `cleanup = "zap"`, which removes any cask that isn't declared in nix. Zap skips the tool's own teardown, so run its uninstall first (for example `rexurrect agent uninstall`) or its launchd agents stay behind.

## Key Files

- `flake.nix` — flake inputs/outputs, entry point
- `home.nix` — main home-manager module, imports everything else
- `work.nix`, `user.nix`, `shell.nix`, `programs.nix` — domain-specific modules
- `darwin/base.nix`, `darwin/work.nix` — macOS-specific (nix-darwin + brew)
- `fnox.nix`, `fnox/config.toml` — secret names, read through fnox. Add a secret here, then run `fnox set --global <NAME>`. Never call `security`.
- `claude-code.nix` — `settings.json` is a real file that Claude writes to. Activation merges the declared settings into it and first drops the set it declared last time. Declare plugins and settings in nix; keep the merge rather than linking the file.

## Formatting

Before making any git commit, run `nixfmt` on all `.nix` files:

```bash
find . -name '*.nix' -not -path '*/\.*' | xargs nixfmt
```

## Adding Packages

When adding a new package, always ask whether it's work-specific. Work packages go in `work.nix`, personal/shared packages go in `home.nix` or `user.nix`.

## Updating Inputs

After `nix flake update <input>` for one package, run `nix store diff-closures` between the old and new system and name every other changed package in the commit message.

## Manual setup

Nix can't declare these. Redo them on a new Mac.

- Spotlight: add `~/Developer` under System Settings > Spotlight > Search Privacy. Agents churn files there and Spotlight re-indexes them. A `.metadata_never_index` file does not work on a folder. Even `sudo` can't edit `VolumeConfiguration.plist` without Full Disk Access, so an activation script can't do it either. Check with `mdfind -onlyin ~/Developer -name AGENTS.md`: no output means it worked.
