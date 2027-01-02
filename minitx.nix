# Mini-ITX hardware-specific fan control & telemetry (MSI MPG B650I EDGE WIFI,
# Ryzen 5 7500F, PNY RTX 4070 SUPER) on Omarchy with Secure Boot enabled.
#
# Imported by `qnm@omarchy` in flake.nix alongside omarchy.nix.
{
  lib,
  pkgs,
  ...
}:

let
  modulesLoadConf = ./minitx/modules-load.conf;
  ccConfigToml = ./minitx/coolercontrol/config.toml;
  ccModesJson = ./minitx/coolercontrol/modes.json;
  ccAlertsJson = ./minitx/coolercontrol/alerts.json;

  configHash = builtins.hashString "sha256" (
    builtins.concatStringsSep "\n" [
      (builtins.readFile modulesLoadConf)
      (builtins.readFile ccConfigToml)
      (builtins.readFile ccModesJson)
      (builtins.readFile ccAlertsJson)
    ]
  );

  minitxFansScript =
    builtins.replaceStrings
      [
        "@MODULES_LOAD_CONF@"
        "@CC_CONFIG_TOML@"
        "@CC_MODES_JSON@"
        "@CC_ALERTS_JSON@"
        "@CONFIG_HASH@"
      ]
      [
        "${modulesLoadConf}"
        "${ccConfigToml}"
        "${ccModesJson}"
        "${ccAlertsJson}"
        configHash
      ]
      (builtins.readFile ./minitx/minitx-fans.sh);
in
{
  # System Arch packages managed via Omarchy's mise bootstrap.packages layer
  # (activation hook lives in omarchy.nix).
  programs.mise.globalConfig.bootstrap.packages = {
    "pacman:coolercontrol" = "latest";
    "pacman:coolercontrold" = "latest";
    "pacman:lm_sensors" = "latest";
  };

  home.packages = [
    (pkgs.writeShellApplication {
      name = "minitx-fans";
      runtimeInputs = with pkgs; [
        coreutils
        diffutils
      ];
      text = minitxFansScript;
    })
  ];

  # Warn on `home-manager switch` if the root-owned /etc fan configs have
  # drifted from the declared templates, without blocking non-interactive
  # switches on sudo/pkexec.
  home.activation.minitxFansCheck = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    stamp_file="/etc/coolercontrol/.minitx-fans.sha256"
    mod_file="/etc/modules-load.d/nct6683.conf"
    if [ ! -f "$mod_file" ] \
      || ! ${pkgs.diffutils}/bin/cmp -s ${lib.escapeShellArg "${modulesLoadConf}"} "$mod_file" \
      || [ ! -f "$stamp_file" ] \
      || [ "$(cat "$stamp_file" 2>/dev/null || true)" != ${lib.escapeShellArg configHash} ]; then
      echo "minitx-fans: system fan config out of sync; run 'minitx-fans apply'" >&2
    fi
  '';
}
