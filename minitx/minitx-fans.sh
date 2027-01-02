set -euo pipefail

MODULES_LOAD_SRC="@MODULES_LOAD_CONF@"
CC_CONFIG_SRC="@CC_CONFIG_TOML@"
CC_MODES_SRC="@CC_MODES_JSON@"
CC_ALERTS_SRC="@CC_ALERTS_JSON@"
EXPECTED_HASH="@CONFIG_HASH@"

STAMP_FILE="/etc/coolercontrol/.minitx-fans.sha256"

usage() {
  cat <<'EOF'
Usage: minitx-fans <status|apply|ui>

Manage Mini-ITX fan control configuration (nct6683 + CoolerControl) on Omarchy.

Commands:
  status   Show service, module, config sync status, and live temps/RPMs
  apply    Install /etc/modules-load.d/nct6683.conf and /etc/coolercontrol/*
           from the Nix-managed templates and restart coolercontrold
  ui       Launch the CoolerControl desktop UI (or print web UI URL)
EOF
}

run_root() {
  local cmd=("$@")
  if [[ $EUID -eq 0 ]]; then
    "${cmd[@]}"
  elif [[ -t 0 ]]; then
    /usr/bin/sudo "${cmd[@]}"
  else
    if command -v omarchy-shell >/dev/null 2>&1; then
      omarchy-shell -q omarchy.polkit expect "${cmd[*]}" "minitx-fans needs root access to apply fan control configuration"
    fi
    /usr/bin/pkexec "${cmd[@]}"
  fi
}

cmd_status() {
  echo "=== Sync State ==="
  if [[ -f /etc/modules-load.d/nct6683.conf ]] && cmp -s "$MODULES_LOAD_SRC" /etc/modules-load.d/nct6683.conf; then
    echo "modules-load.d: in sync (/etc/modules-load.d/nct6683.conf)"
  else
    echo "modules-load.d: OUT OF SYNC (run 'minitx-fans apply')"
  fi

  if [[ -f "$STAMP_FILE" ]] && [[ "$(cat "$STAMP_FILE")" == "$EXPECTED_HASH" ]]; then
    echo "coolercontrol:  in sync ($EXPECTED_HASH)"
  else
    echo "coolercontrol:  OUT OF SYNC (run 'minitx-fans apply')"
  fi

  if [[ -d /sys/module/nct6683 ]]; then
    echo "nct6683 module: loaded"
  else
    echo "nct6683 module: NOT LOADED"
  fi

  if [[ -x /usr/bin/systemctl ]]; then
    local svc_state
    svc_state=$(/usr/bin/systemctl is-active coolercontrold.service 2>/dev/null || true)
    echo "coolercontrold: ${svc_state:-unknown}"
  fi

  if [[ -x /usr/bin/powerprofilesctl ]]; then
    local pp
    pp=$(/usr/bin/powerprofilesctl get 2>/dev/null || true)
    [[ -n "$pp" ]] && echo "power profile:  $pp"
  fi

  echo ""
  echo "=== GPU (RTX 4070 SUPER) ==="
  if [[ -x /usr/bin/nvidia-smi ]]; then
    /usr/bin/nvidia-smi --query-gpu=name,temperature.gpu,fan.speed,power.draw --format=csv,noheader
  fi

  echo ""
  echo "=== Motherboard & CPU Sensors ==="
  if [[ -x /usr/bin/sensors ]]; then
    /usr/bin/sensors nct6687-isa-0a20 k10temp-pci-00c3 nvme-pci-0200 2>/dev/null || /usr/bin/sensors
  fi
}

cmd_apply_root() {
  if [[ $EUID -ne 0 ]]; then
    echo "minitx-fans: _apply-root must be run as root" >&2
    exit 1
  fi
  install -d -m 0755 /etc/modules-load.d /etc/coolercontrol
  install -m 0644 "$MODULES_LOAD_SRC" /etc/modules-load.d/nct6683.conf
  /usr/bin/modprobe nct6683
  if /usr/bin/systemctl is-active --quiet coolercontrold.service 2>/dev/null; then
    /usr/bin/systemctl stop coolercontrold.service
  fi
  install -m 0644 "$CC_CONFIG_SRC" /etc/coolercontrol/config.toml
  install -m 0644 "$CC_MODES_SRC" /etc/coolercontrol/modes.json
  install -m 0644 "$CC_ALERTS_SRC" /etc/coolercontrol/alerts.json
  printf '%s\n' "$EXPECTED_HASH" > "$STAMP_FILE"
  chmod 0644 "$STAMP_FILE"
  /usr/bin/systemctl enable --now coolercontrold.service
}

cmd_apply() {
  local self
  self=$(readlink -f "$0")
  run_root "$self" _apply-root
  echo "minitx-fans: applied config and restarted coolercontrold.service"
}

cmd_ui() {
  if [[ -x /usr/bin/coolercontrol ]]; then
    exec /usr/bin/coolercontrol
  else
    echo "CoolerControl Web UI: https://127.0.0.1:11987"
  fi
}

case "${1:-status}" in
  status) cmd_status ;;
  apply)  cmd_apply ;;
  _apply-root) cmd_apply_root ;;
  ui)     cmd_ui ;;
  -h|--help|help) usage ;;
  *)
    echo "Unknown subcommand: $1" >&2
    usage >&2
    exit 2
    ;;
esac
