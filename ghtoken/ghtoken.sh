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
git_config=${GHTOKEN_GIT_FETCH_PUSH:-}
work_root=
if [ -n "${GHTOKEN_WORK_ORG:-}" ]; then
  work_root=$(realpath "$HOME/Developer/$GHTOKEN_WORK_ORG" 2>/dev/null) || work_root=
fi
if [ -n "$work_root" ]; then
  case "$(realpath .)/" in
    "$work_root"/*)
      ref=$work_ref
      keychain_service=claude-gh-token-work
      git_config=${GHTOKEN_GIT_FETCH_ONLY:-}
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
if [ -n "$git_config" ]; then
  printf 'export GIT_CONFIG_SYSTEM=%q\n' "$git_config" >>"$CLAUDE_ENV_FILE"
fi
