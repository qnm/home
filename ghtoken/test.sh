#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/ghtoken.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failed=0

home="$tmp/home"
mkdir -p "$tmp/ok" "$tmp/fail" "$tmp/empty" "$tmp/hang" "$tmp/tools" "$home/Developer/amberelectric/repo" "$home/Developer/qnm/repo"
printf '#!/bin/sh\necho "tok:$2"\n' >"$tmp/ok/op"
printf '#!/bin/sh\nexit 1\n' >"$tmp/fail/op"
printf '#!/bin/sh\necho ""\n' >"$tmp/empty/op"
printf '#!/bin/sh\ntouch "%s"\nexec sleep 30\n' "$tmp/op-ran" >"$tmp/hang/op"
printf '#!/bin/sh\ncase "$*" in\n"find-generic-password -s claude-gh-token -w") echo keychain-tok ;;\n"find-generic-password -s claude-gh-token-work -w") echo keychain-work-tok ;;\n*) exit 44 ;;\nesac\n' >"$tmp/tools/security"
chmod +x "$tmp"/*/op "$tmp/tools/security"
ln -s "$(command -v timeout)" "$tmp/tools/timeout"

work_dir="$home/Developer/amberelectric/repo"
personal_dir="$home/Developer/qnm/repo"

run() {
  local bin=$1 envfile=$2 dir=$3
  shift 3
  (cd "$dir" && env -i HOME="$home" PATH="$tmp/$bin:$tmp/tools:/usr/bin:/bin" CLAUDE_ENV_FILE="$envfile" GHTOKEN_WORK_ORG=amberelectric GHTOKEN_SECURITY=/usr/bin/false "$@" bash "$script" 2>&1)
}

expect() {
  local name=$1 want=$2 got=$3
  [ "$got" = "$want" ] && return
  echo "FAIL $name: wanted '$want', got '$got'"
  failed=1
}

f="$tmp/env1"
run ok "$f" "$work_dir" >/dev/null
expect work-dir-reads-work-item "export GH_TOKEN=tok:op://Employee/github-read-mostly-pat-token/credential" "$(sed 's/\\//g' "$f")"

f="$tmp/env2"
run ok "$f" "$personal_dir" >/dev/null
expect other-dir-reads-personal-item "export GH_TOKEN=tok:op://Employee/gh pat/token" "$(sed 's/\\//g' "$f")"

run ok "$f" "$personal_dir" >/dev/null
expect second-run-does-not-duplicate "1" "$(grep -c GH_TOKEN "$f")"

f="$tmp/env2b"
mkdir -p "$tmp/home2/x"
(cd "$tmp/home2/x" && env -i HOME="$tmp/home2" GHTOKEN_WORK_ORG=amberelectric PATH="$tmp/ok:$tmp/tools:/usr/bin:/bin" CLAUDE_ENV_FILE="$f" bash "$script") >/dev/null
expect missing-work-dir-reads-personal-item "export GH_TOKEN=tok:op://Employee/gh pat/token" "$(sed 's/\\//g' "$f")"

f="$tmp/env2c"
(cd "$work_dir" && env -i HOME="$home" PATH="$tmp/ok:$tmp/tools:/usr/bin:/bin" CLAUDE_ENV_FILE="$f" bash "$script") >/dev/null
expect unset-org-reads-personal-item "export GH_TOKEN=tok:op://Employee/gh pat/token" "$(sed 's/\\//g' "$f")"

keychain="$tmp/tools/security"

f="$tmp/env9"
run hang "$f" "$personal_dir" GHTOKEN_SECURITY="$keychain" GHTOKEN_OP_TIMEOUT=1 >/dev/null
expect other-dir-reads-keychain-first "export GH_TOKEN=keychain-tok" "$(cat "$f")"

f="$tmp/env10"
run hang "$f" "$work_dir" GHTOKEN_SECURITY="$keychain" GHTOKEN_OP_TIMEOUT=1 >/dev/null
expect work-dir-reads-its-own-keychain-item "export GH_TOKEN=keychain-work-tok" "$(cat "$f")"
expect keychain-hit-never-runs-op "no" "$([ -e "$tmp/op-ran" ] && echo yes || echo no)"

f="$tmp/env11"
SECONDS=0
run hang "$f" "$personal_dir" GHTOKEN_OP_TIMEOUT=1 >/dev/null
expect op-hang-is-cut-short "yes" "$([ "$SECONDS" -lt 10 ] && echo yes || echo "no, ${SECONDS}s")"
expect op-hang-writes-nothing "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

f="$tmp/env3"
run ok "$f" "$work_dir" GH_TOKEN=already >/dev/null
expect keeps-existing-token "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

f="$tmp/env4"
out=$(run fail "$f" "$work_dir")
expect op-failure-warns "ghtoken: could not read op://Employee/github-read-mostly-pat-token/credential, gh falls back to the 1Password plugin" "$out"
expect op-failure-writes-nothing "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

f="$tmp/env5"
run empty "$f" "$personal_dir" >/dev/null
expect empty-token-writes-nothing "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

out=$(cd "$work_dir" && env -i HOME="$home" GHTOKEN_WORK_ORG=amberelectric PATH="$tmp/ok:/usr/bin:/bin" bash "$script" 2>&1)
expect no-env-file-is-a-noop "" "$out"

f="$tmp/env6"
run ok "$f" "$work_dir" GHTOKEN_GIT_FETCH_PUSH=/fp GHTOKEN_GIT_FETCH_ONLY=/fo >/dev/null
expect work-dir-only-fetches-over-https "export GIT_CONFIG_SYSTEM=/fo" "$(grep GIT_CONFIG "$f")"

f="$tmp/env7"
run ok "$f" "$personal_dir" GHTOKEN_GIT_FETCH_PUSH=/fp GHTOKEN_GIT_FETCH_ONLY=/fo >/dev/null
expect other-dir-fetches-and-pushes-over-https "export GIT_CONFIG_SYSTEM=/fp" "$(grep GIT_CONFIG "$f")"

f="$tmp/env8"
run fail "$f" "$personal_dir" GHTOKEN_GIT_FETCH_PUSH=/fp GHTOKEN_GIT_FETCH_ONLY=/fo >/dev/null
expect no-token-keeps-ssh "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

[ "$failed" = 0 ] && echo "ghtoken: all tests pass"
exit "$failed"
