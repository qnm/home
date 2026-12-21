ref="${GHTOKEN_OP_REF:-op://Employee/github-read-mostly-pat-token/credential}"

[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
[ -n "${GH_TOKEN:-}${GITHUB_TOKEN:-}" ] && exit 0
if [ -f "$CLAUDE_ENV_FILE" ] && grep -q '^export GH_TOKEN=' "$CLAUDE_ENV_FILE"; then
  exit 0
fi

if ! token=$(op read "$ref" 2>/dev/null) || [ -z "$token" ]; then
  echo "ghtoken: could not read $ref, gh falls back to the 1Password plugin" >&2
  exit 0
fi

printf 'export GH_TOKEN=%q\n' "$token" >>"$CLAUDE_ENV_FILE"
