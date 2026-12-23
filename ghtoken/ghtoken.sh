work_ref="${GHTOKEN_WORK_REF:-op://Employee/github-read-mostly-pat-token/credential}"
personal_ref="${GHTOKEN_PERSONAL_REF:-op://Employee/gh pat/token}"
op_timeout="${GHTOKEN_OP_TIMEOUT:-20}"
security_bin="${GHTOKEN_SECURITY:-/usr/bin/security}"

[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
[ -n "${GH_TOKEN:-}${GITHUB_TOKEN:-}" ] && exit 0
if [ -f "$CLAUDE_ENV_FILE" ] && grep -q '^export GH_TOKEN=' "$CLAUDE_ENV_FILE"; then
  exit 0
fi

ref=$personal_ref
keychain_service=claude-gh-token
mode=fetch-push
work_org=$(workorg) || work_org=
work_root=
if [ -n "$work_org" ]; then
  work_root=$(realpath "$HOME/Developer/$work_org" 2>/dev/null) || work_root=
else
  echo "ghtoken: no work org found, using the personal token" >&2
fi
if [ -n "$work_root" ]; then
  case "$(realpath .)/" in
    "$work_root"/*)
      ref=$work_ref
      keychain_service=claude-gh-token-work
      mode=fetch-only
      ;;
  esac
fi

token=$(timeout -k 5 "$op_timeout" "$security_bin" find-generic-password -s "$keychain_service" -w 2>/dev/null) || token=
if [ -z "$token" ]; then
  token=$(timeout -k 5 "$op_timeout" op read "$ref" 2>/dev/null) || token=
fi
if [ -z "$token" ]; then
  echo "ghtoken: could not read $ref, gh falls back to the 1Password plugin" >&2
  exit 0
fi

printf 'export GH_TOKEN=%q\n' "$token" >>"$CLAUDE_ENV_FILE"

# Git uses the first of two equally long rewrites, and reads the system config
# first. So these rules go in a system config, to beat the ones in ~/.gitconfig.
[ -n "$work_org" ] && [ -n "${GHTOKEN_SYSTEM_GITCONFIG:-}" ] || exit 0
https="https://github.com/$work_org/"
ssh="git@github.com:$work_org/"
config_dir="${XDG_CACHE_HOME:-$HOME/.cache}/claude-ghtoken"
git_config="$config_dir/$mode.gitconfig"
mkdir -p "$config_dir"
tmp_config=$(mktemp "$config_dir/XXXXXX")
{
  printf '[include]\n\tpath = "%s"\n' "$GHTOKEN_SYSTEM_GITCONFIG"
  printf '[url "%s"]\n\tinsteadOf = "%s"\n\tinsteadOf = "%s"\n' "$https" "$https" "$ssh"
  if [ "$mode" = fetch-only ]; then
    # The second line keeps SSH remotes pushing over SSH.
    printf '[url "%s"]\n\tpushInsteadOf = "%s"\n\tpushInsteadOf = "%s"\n' "$ssh" "$https" "$ssh"
  fi
} >"$tmp_config"
mv -f "$tmp_config" "$git_config"
printf 'export GIT_CONFIG_SYSTEM=%q\n' "$git_config" >>"$CLAUDE_ENV_FILE"
