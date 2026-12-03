#!/usr/bin/env bash
set -euo pipefail

dir="$(cd "$(dirname "$0")" && pwd)"
tmp=$(mktemp -d)
trap '{ [ -s "$BG" ] && kill "$(cat "$BG")"; } 2>/dev/null || true; rm -rf "$tmp"' EXIT
failed=0
export L="$tmp/.cache/claude-heavy.lock" LOG="$tmp/order.log" BG="$tmp/bg.pid"
mkdir -p "$tmp/bin"

fake() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"$tmp/bin/$1"
  chmod +x "$tmp/bin/$1"
}
probe='flock -n "$L" true && echo free || echo held'
fake pnpm "case \"\$*\" in
  *sleep-test*) echo \"\$TAG start\" >>\"\$LOG\"; sleep 1; echo \"\$TAG end\" >>\"\$LOG\" ;;
  *daemon*) sleep 31 >/dev/null 2>&1 & echo \$! >\"\$BG\" ;;
  'run check') tsc & eslint & wait ;;
  *) $probe ;;
esac"
fake tsc "$probe"
fake eslint "$probe"
fake git "case \"\$*\" in *commit*) pnpm run check ;; *) $probe ;; esac"
fake fnm 'while [ "$1" != -- ]; do shift; done; shift; exec "$@"'

expect() {
  local name=$1 want=$2 got=$3
  [ "$got" = "$want" ] && echo "ok   $name" && return
  echo "FAIL $name: wanted '$want', got '$got'"
  failed=1
}

session_start() {
  HOME="$tmp" functions="$dir/heavylock.sh" bash "$dir/session-start.sh" </dev/null
}

CLAUDE_ENV_FILE='' session_start
expect no-env-file-is-a-no-op "" "$(ls "$tmp/.cache" 2>/dev/null)"

env_file="$tmp/sessionstart-hook-0.sh"
CLAUDE_ENV_FILE="$env_file" session_start
CLAUDE_ENV_FILE="$env_file" session_start
expect env-file-written-once 1 "$(grep -c '^heavylock_run()' "$env_file")"

shells=(bash)
command -v zsh >/dev/null && shells+=(zsh)

for sh in "${shells[@]}"; do
  run() {
    HOME="$tmp" PATH="$tmp/bin:$PATH" HEAVYLOCK_WAIT=20 "$sh" -c ". '$env_file'; $1"
  }

  expect "$sh non-heavy-takes-no-lock" free "$(run 'pnpm install')"
  expect "$sh git-status-takes-no-lock" free "$(run 'git status')"
  expect "$sh heavy-holds-lock" held "$(run 'pnpm --filter backend run test -- foo')"
  expect "$sh git-commit-holds-lock" "held held" "$(run 'git -C . commit -m x' | xargs)"

  start=$SECONDS
  expect "$sh nested-check-runs-tsc-and-eslint-under-one-lock" "held held" "$(run 'pnpm run check' | xargs)"
  expect "$sh fnm-exec-pnpm-does-not-deadlock" "held" "$(run 'fnm exec --using=24 -- pnpm test')"
  expect "$sh nested-calls-did-not-wait" yes "$([ $((SECONDS - start)) -lt 5 ] && echo yes || echo no)"

  : >"$LOG"
  run 'TAG=A pnpm test sleep-test' &
  sleep 0.3
  run 'TAG=B pnpm test sleep-test'
  wait
  expect "$sh two-heavy-commands-serialize" "A start A end B start B end" "$(xargs <"$LOG")"

  : >"$LOG"
  run 'TAG=A pnpm install sleep-test' &
  sleep 0.3
  run 'TAG=B pnpm install sleep-test'
  wait
  expect "$sh two-light-commands-overlap" "A start B start A end B end" "$(xargs <"$LOG")"

  run 'pnpm test daemon'
  expect "$sh background-child-does-not-keep-lock" free "$(flock -n "$L" true && echo free || echo held)"
  kill "$(cat "$BG")" 2>/dev/null || true
done

exit "$failed"
