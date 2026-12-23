# Prints the GitHub org for work repos, which are checked out under
# ~/Developer/<org>/. macOS keeps it in the Keychain. Linux has no Keychain, so
# it keeps it in ~/.config/work-org.
security_bin="${WORKORG_SECURITY:-/usr/bin/security}"

org=$(timeout -k 5 20 "$security_bin" find-generic-password -s claude-gh-work-org -w 2>/dev/null) || org=
if [ -z "$org" ]; then
  org=$(cat "${XDG_CONFIG_HOME:-$HOME/.config}/work-org" 2>/dev/null) || org=
fi

# The name ends up in paths and git config, so take only what GitHub allows.
[[ $org =~ ^[A-Za-z0-9-]+$ ]] || exit 1
printf '%s\n' "$org"
