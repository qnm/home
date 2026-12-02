#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/heavylock.sh"
tmp=$(mktemp -d)
bg_pid=
trap '[ -n "$bg_pid" ] && kill "$bg_pid" 2>/dev/null; rm -rf "$tmp"' EXIT
failed=0
mkdir -p "$tmp/.cache"
lock="$tmp/.cache/claude-heavy.lock"

wrap() {
  jq -n --arg c "$1" '{tool_input: {command: $c}}' |
    HOME="$tmp" HEAVYLOCK_WAIT=2 bash "$script" |
    jq -r '.hookSpecificOutput.updatedInput.command'
}

expect() {
  local name=$1 want=$2 got=$3
  [ "$got" = "$want" ] && return
  echo "FAIL $name: wanted '$want', got '$got'"
  failed=1
}

expect unmatched-command-passes-through "" "$(jq -n '{tool_input: {command: "ls"}}' | HOME="$tmp" bash "$script")"

held=$(L="$lock" bash -c "$(wrap ': lint; flock -n "$L" true && echo free || echo held')")
expect lock-held-while-command-runs held "$(tail -n1 <<<"$held")"

bash -c "$(wrap ": lint; sleep 30 >/dev/null 2>&1 & echo \$! >'$tmp/bg.pid'")"
bg_pid=$(cat "$tmp/bg.pid")
kill -0 "$bg_pid"
expect background-child-does-not-keep-lock free "$(flock -n "$lock" true && echo free || echo held)"

exit "$failed"
