# Omarchy-only host settings, imported by the `qnm@omarchy` entry in flake.nix.
{
  config,
  lib,
  pkgs,
  ...
}:

{
  # Desktop prefs carried over from the macOS setup (see darwin/base.nix):
  # caps lock as control, and content-following ("natural") scrolling.
  #
  # `hypr/input.lua` is Omarchy's user-override file: it is loaded after
  # Omarchy's defaults, so only the keys set here change. Taking the file over
  # replaces the commented template Omarchy ships; `omarchy refresh config
  # hypr/input.lua` restores that template, and the next `home-manager switch`
  # re-asserts this one.
  xdg.configFile."hypr/input.lua" = {
    force = true;
    text = ''
      hl.config({
        input = {
          -- caps lock -> control (macOS remapCapsLockToControl)
          kb_options = "ctrl:nocaps",

          -- scroll like content, not like a viewport
          -- (macOS unnaturalscrollwheels)
          natural_scroll = true,

          touchpad = {
            natural_scroll = true,
          },
        },
      })
    '';
  };

  home.activation.hyprReload = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    if [ -d "$runtime_dir/hypr" ] && [ -x /usr/bin/hyprctl ]; then
      sig=$(ls -t "$runtime_dir/hypr" 2>/dev/null | head -n 1 || true)
      if [ -n "$sig" ]; then
        XDG_RUNTIME_DIR="$runtime_dir" HYPRLAND_INSTANCE_SIGNATURE="$sig" /usr/bin/hyprctl reload >/dev/null 2>&1 || true
      fi
    fi
  '';

  # No work skills on this machine.
  qnm.skills.enable = false;

  # Omarchy 4.6.x loads its environment from /usr/share/omarchy/default/bash/.
  # Keep env-bootstrap before HM's interactive return so non-interactive SSH
  # shells still get OMARCHY_PATH and mise shims, then source Nix and Omarchy's
  # interactive rc (aliases, functions, cached starship/zoxide, mise activate).
  programs.bash = {
    bashrcExtra = ''
      [[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap
      if [[ -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]]; then
        source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
      fi
    '';

    initExtra = ''
      [[ -r "''${OMARCHY_PATH:-/usr/share/omarchy}/default/bash/rc" ]] && source "''${OMARCHY_PATH:-/usr/share/omarchy}/default/bash/rc"
    '';
  };

  # Omarchy's default/bash/init already initializes starship (with caching)
  # using ~/.config/starship.toml, so skip HM's duplicate bash hook.
  programs.starship.enableBashIntegration = false;

  # Use Omarchy/Arch's native GUI binaries for GPU apps so they link against
  # the system glibc and NVIDIA driver without nixGL version drift. Declared
  # below under programs.mise.globalConfig.bootstrap.packages.
  programs.ghostty = {
    package = null;
    installVimSyntax = false;
    systemd.enable = false;
  };
  programs.zed-editor.package = null;
  programs.vscode.package = null;

  # Use Omarchy's system mise (/usr/bin/mise) instead of installing a second
  # copy from nixpkgs (shared settings live in programs.nix).
  #
  # Note: Omarchy 4.6.x no longer declares pi in
  # /etc/mise/conf.d/omarchy-tools.toml, so the old disable_tools = ["pi"]
  # override is gone. Omarchy's /etc/mise/conf.d/omarchy.toml keeps
  # upgrade.auto_prune = false and hook_env.cache_ttl = "5s".
  programs.mise = {
    package = null;
    # Disable HM's generated shell integrations to avoid warnings with
    # package = null; Omarchy's bash init activates mise for bash, and fish is
    # activated below.
    enableBashIntegration = false;
    enableZshIntegration = false;
    enableFishIntegration = false;
    enableNushellIntegration = false;
    globalConfig.bootstrap.packages = {
      "pacman:antigravity" = "latest";
      "pacman:antigravity-cli" = "latest";
      "pacman:ghostty" = "latest";
      "pacman:zed" = "latest";
      "pacman:visual-studio-code-bin" = "latest";
    };
  };

  # Ensure declared pacman bootstrap packages are present. Apply only when
  # attached to a TTY so non-interactive SSH switches never hang on sudo.
  home.activation.miseBootstrapPackages =
    lib.hm.dag.entryAfter [ "linkGeneration" "miseMutableConfig" ]
      ''
        if [ -x /usr/bin/mise ] && [ -x /usr/bin/pacman ]; then
          status_out=$(NO_COLOR=1 PATH="/usr/bin:$PATH" /usr/bin/mise bootstrap packages status 2>/dev/null || true)
          if [ -n "$status_out" ] && printf '%s\n' "$status_out" | ${pkgs.gnugrep}/bin/grep -qv 'installed$'; then
            if [ -t 0 ]; then
              PATH="/usr/bin:$PATH" run /usr/bin/mise bootstrap packages apply \
                || echo "mise: bootstrap packages apply failed, switch again or run it manually"
            else
              echo "mise: missing bootstrap packages; run 'mise bootstrap packages apply':" >&2
              printf '%s\n' "$status_out" >&2
            fi
          fi
        fi
      '';

  # Activate Omarchy's system mise in fish shells.
  programs.fish.interactiveShellInit = ''
    if test -x /usr/bin/mise
      /usr/bin/mise activate fish | source
    end
  '';

  # pi's DeepInfra credential, read at launch from a 0600 file outside the
  # store. pi.nix exports `DEEPINFRA_API_KEY` from it before exec'ing pi, and
  # pi-deepinfra falls back to that when auth.json holds no stored credential.
  #
  # `pi-deepinfra-key` refills the file from the `Deepinfra API` API-credential
  # item in 1Password. It cannot just call `op read`: 1Password's CLI must run
  # inside the desktop app's own systemd scope, and uwsm gives every app its
  # own, so the app answers "peer was not in the correct application group".
  # The script re-enters the app's cgroup via pkexec and reads the key there.
  programs.pi.coding-agent.environment = {
    DEEPINFRA_API_KEY.file = "${config.home.homeDirectory}/.config/pi/deepinfra.key";
  };

  home.packages = [
    (pkgs.writeShellApplication {
      name = "pi-deepinfra-key";
      runtimeInputs = with pkgs; [
        coreutils
        curl
        gnugrep
        gnused
      ];
      text = builtins.readFile ./bin/pi-deepinfra-key;
      # SC2016: the `$1`-style arguments inside the single-quoted pkexec payload
      # belong to the shell it spawns, not to this script.
      excludeShellChecks = [ "SC2016" ];
    })
  ];
}
