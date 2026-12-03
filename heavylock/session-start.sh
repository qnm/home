[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
mkdir -p "$HOME/.cache"
grep -qs '^heavylock_run()' "$CLAUDE_ENV_FILE" && exit 0
{
  printf "heavylock_flock='%s'\n" "$(command -v flock)"
  cat "$functions"
} >>"$CLAUDE_ENV_FILE"
