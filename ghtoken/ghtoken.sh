work_ref="${GHTOKEN_WORK_REF:-op://Employee/github-read-mostly-pat-token/credential}"
personal_ref="${GHTOKEN_PERSONAL_REF:-op://Employee/gh pat/token}"

[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
[ -n "${GH_TOKEN:-}${GITHUB_TOKEN:-}" ] && exit 0
if [ -f "$CLAUDE_ENV_FILE" ] && grep -q '^export GH_TOKEN=' "$CLAUDE_ENV_FILE"; then
  exit 0
fi

ref=$personal_ref
work_root=
if [ -n "${GHTOKEN_WORK_ORG:-}" ]; then
  work_root=$(realpath "$HOME/Developer/$GHTOKEN_WORK_ORG" 2>/dev/null) || work_root=
fi
if [ -n "$work_root" ]; then
  case "$(realpath .)/" in
    "$work_root"/*) ref=$work_ref ;;
  esac
fi

if ! token=$(op read "$ref" 2>/dev/null) || [ -z "$token" ]; then
  echo "ghtoken: could not read $ref, gh falls back to the 1Password plugin" >&2
  exit 0
fi

printf 'export GH_TOKEN=%q\n' "$token" >>"$CLAUDE_ENV_FILE"
