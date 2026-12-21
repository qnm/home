#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/ghtoken.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failed=0

mkdir -p "$tmp/ok" "$tmp/fail" "$tmp/empty"
printf '#!/bin/sh\necho "github_pat_abc"\n' >"$tmp/ok/op"
printf '#!/bin/sh\nexit 1\n' >"$tmp/fail/op"
printf '#!/bin/sh\necho ""\n' >"$tmp/empty/op"
chmod +x "$tmp"/*/op

run() {
  local bin=$1 envfile=$2
  shift 2
  env -i PATH="$tmp/$bin:/usr/bin:/bin" CLAUDE_ENV_FILE="$envfile" "$@" bash "$script" 2>&1
}

expect() {
  local name=$1 want=$2 got=$3
  [ "$got" = "$want" ] && return
  echo "FAIL $name: wanted '$want', got '$got'"
  failed=1
}

f="$tmp/env1"
run ok "$f" >/dev/null
expect writes-token "export GH_TOKEN=github_pat_abc" "$(cat "$f")"

run ok "$f" >/dev/null
expect second-run-does-not-duplicate "1" "$(grep -c GH_TOKEN "$f")"

f="$tmp/env2"
run ok "$f" GH_TOKEN=already >/dev/null
expect keeps-existing-token "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

f="$tmp/env3"
out=$(run fail "$f")
expect op-failure-warns "ghtoken: could not read op://Employee/github-read-mostly-pat-token/credential, gh falls back to the 1Password plugin" "$out"
expect op-failure-writes-nothing "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

f="$tmp/env4"
run empty "$f" >/dev/null
expect empty-token-writes-nothing "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

out=$(env -i PATH="$tmp/ok:/usr/bin:/bin" bash "$script" 2>&1)
expect no-env-file-is-a-noop "" "$out"

[ "$failed" = 0 ] && echo "ghtoken: all tests pass"
exit "$failed"
