fnox_bin="${WORKORG_FNOX:-fnox}"

org=$(timeout -k 5 20 "$fnox_bin" -c "${XDG_CONFIG_HOME:-$HOME/.config}/fnox/config.toml" get GH_WORK_ORG 2>/dev/null) || org=
if [ -z "$org" ]; then
  org=$(cat "${XDG_CONFIG_HOME:-$HOME/.config}/work-org" 2>/dev/null) || org=
fi

# The name ends up in paths and git config, so take only what GitHub allows.
[[ $org =~ ^[A-Za-z0-9-]+$ ]] || exit 1
printf '%s\n' "$org"
