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

  # Use Omarchy's system mise (/usr/bin/mise) instead of installing a second
  # copy from nixpkgs. mutableSettings writes HM's fragment to
  # ~/.config/mise/conf.d/50-home-manager.toml so `mise use --global` keeps
  # working on ~/.config/mise/config.toml.
  #
  # Note: Omarchy 4.6.x no longer declares pi in
  # /etc/mise/conf.d/omarchy-tools.toml, so the old disable_tools = ["pi"]
  # override is gone. Omarchy's /etc/mise/conf.d/omarchy.toml keeps
  # upgrade.auto_prune = false and hook_env.cache_ttl = "5s".
  programs.mise = {
    enable = true;
    package = null;
    mutableSettings = true;
    # Disable HM's generated shell integrations to avoid warnings with
    # package = null; Omarchy's bash init activates mise for bash, and fish is
    # activated below.
    enableBashIntegration = false;
    enableZshIntegration = false;
    enableFishIntegration = false;
    enableNushellIntegration = false;
    globalConfig = {
      settings = {
        experimental = true;
      };
      # Declare global mise tools here (native backends or `nix:<attr>`).
      tools = {
        "npm:ccstatusline" = "2.2.34";
      };
    };
  };

  # Run ccstatusline from mise's shim instead of spawning bunx on every refresh.
  programs.claude-code.settings.statusLine.command =
    lib.mkForce "${config.home.homeDirectory}/.local/share/mise/shims/ccstatusline";

  # Activate Omarchy's system mise in fish shells.
  programs.fish.interactiveShellInit = ''
    if test -x /usr/bin/mise
      /usr/bin/mise activate fish | source
    end
  '';

  # Mirror nix-darwin's homebrew activation: sync declared global mise tools
  # after linkGeneration and miseMutableConfig have placed the config files.
  # Do not prune here — Omarchy sets upgrade.auto_prune = false so running
  # sessions do not lose binaries underneath them.
  home.activation.miseInstall = lib.hm.dag.entryAfter [ "linkGeneration" "miseMutableConfig" ] ''
    if [ -x /usr/bin/mise ]; then
      PATH="${
        lib.makeBinPath [
          pkgs.nodejs_22
          pkgs.bun
        ]
      }:$PATH" \
        run /usr/bin/mise install || echo "mise: install failed, switch again to retry"
    fi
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
