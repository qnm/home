#!/usr/bin/env bash
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/ghtoken.sh"
workorg_script="$(cd "$(dirname "$0")/.." && pwd)/workorg/workorg.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failed=0

home="$tmp/home"
mkdir -p "$tmp/ok" "$tmp/fail" "$tmp/empty" "$tmp/hang" "$tmp/tools" "$home/Developer/acme/repo" "$home/Developer/qnm/repo"
printf '#!/bin/sh\necho "tok:$2"\n' >"$tmp/ok/op"
printf '#!/bin/sh\nexit 1\n' >"$tmp/fail/op"
printf '#!/bin/sh\necho ""\n' >"$tmp/empty/op"
printf '#!/bin/sh\ntouch "%s"\nexec sleep 30\n' "$tmp/op-ran" >"$tmp/hang/op"
cat >"$tmp/tools/fnox" <<'EOF'
#!/bin/sh
config="${XDG_CONFIG_HOME:-$HOME/.config}/fnox/config.toml"
case "$*" in
"-c $config get GH_WORK_ORG") echo acme ;;
"-c $config get GH_TOKEN_PERSONAL") echo fnox-tok ;;
"-c $config get GH_TOKEN_WORK") echo fnox-work-tok ;;
"get GH_TOKEN_PERSONAL") [ -f fnox.toml ] && echo repo-tok ;;
*) exit 44 ;;
esac
EOF
chmod +x "$tmp"/*/op "$tmp/tools/fnox"
ln -s "$(command -v timeout)" "$tmp/tools/timeout"
printf '#!/bin/sh\nexec bash -euo pipefail "%s"\n' "$workorg_script" >"$tmp/tools/workorg"
chmod +x "$tmp/tools/workorg"
mkdir -p "$home/.config" "$tmp/home2/.config"
echo acme >"$home/.config/work-org"
echo acme >"$tmp/home2/.config/work-org"

work_dir="$home/Developer/acme/repo"
personal_dir="$home/Developer/qnm/repo"

run() {
  local bin=$1 envfile=$2 dir=$3
  shift 3
  (cd "$dir" && env -i HOME="$home" PATH="$tmp/$bin:$tmp/tools:/usr/bin:/bin" CLAUDE_ENV_FILE="$envfile" WORKORG_FNOX=/usr/bin/false GHTOKEN_FNOX=/usr/bin/false "$@" bash "$script" 2>&1)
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
(cd "$tmp/home2/x" && env -i HOME="$tmp/home2" WORKORG_FNOX=/usr/bin/false GHTOKEN_FNOX=/usr/bin/false PATH="$tmp/ok:$tmp/tools:/usr/bin:/bin" CLAUDE_ENV_FILE="$f" bash "$script") >/dev/null
expect missing-work-dir-reads-personal-item "export GH_TOKEN=tok:op://Employee/gh pat/token" "$(sed 's/\\//g' "$f")"

f="$tmp/env2c"
(cd "$work_dir" && env -i HOME="$home" XDG_CONFIG_HOME="$tmp/noconfig" WORKORG_FNOX=/usr/bin/false GHTOKEN_FNOX=/usr/bin/false PATH="$tmp/ok:$tmp/tools:/usr/bin:/bin" CLAUDE_ENV_FILE="$f" bash "$script") >/dev/null
expect unset-org-reads-personal-item "export GH_TOKEN=tok:op://Employee/gh pat/token" "$(sed 's/\\//g' "$f")"

fnox="$tmp/tools/fnox"

f="$tmp/env9"
run hang "$f" "$personal_dir" GHTOKEN_FNOX="$fnox" GHTOKEN_OP_TIMEOUT=1 >/dev/null
expect other-dir-reads-fnox-first "export GH_TOKEN=fnox-tok" "$(cat "$f")"

f="$tmp/env10"
run hang "$f" "$work_dir" GHTOKEN_FNOX="$fnox" GHTOKEN_OP_TIMEOUT=1 >/dev/null
expect work-dir-reads-its-own-fnox-secret "export GH_TOKEN=fnox-work-tok" "$(cat "$f")"
expect fnox-hit-never-runs-op "no" "$([ -e "$tmp/op-ran" ] && echo yes || echo no)"

f="$tmp/env14"
mkdir "$home/Developer/qnm/fnox-repo"
touch "$home/Developer/qnm/fnox-repo/fnox.toml"
run hang "$f" "$home/Developer/qnm/fnox-repo" GHTOKEN_FNOX="$fnox" GHTOKEN_OP_TIMEOUT=1 >/dev/null
expect ignores-the-fnox-toml-of-a-repo "export GH_TOKEN=fnox-tok" "$(cat "$f")"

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

out=$(cd "$work_dir" && env -i HOME="$home" PATH="$tmp/ok:/usr/bin:/bin" bash "$script" 2>&1)
expect no-env-file-is-a-noop "" "$out"

rewrites() {
  grep -cE "$1" "$(sed -n 's/^export GIT_CONFIG_SYSTEM=//p' "$2")"
}

f="$tmp/env6"
run ok "$f" "$work_dir" GHTOKEN_SYSTEM_GITCONFIG=/dev/null >/dev/null
cfg=$(sed -n 's/^export GIT_CONFIG_SYSTEM=//p' "$f")
git init -q "$tmp/remotes"
for url in https://github.com/acme/x git@github.com:acme/x; do
  git -C "$tmp/remotes" config remote.origin.url "$url"
  got() { HOME="$home" GIT_CONFIG_SYSTEM="$cfg" git -C "$tmp/remotes" remote get-url "$@" origin; }
  expect "work-dir-fetches-over-https $url" "https://github.com/acme/x" "$(got)"
  expect "work-dir-pushes-over-ssh $url" "git@github.com:acme/x" "$(got --push)"
done

f="$tmp/env7"
run ok "$f" "$personal_dir" GHTOKEN_SYSTEM_GITCONFIG=/dev/null >/dev/null
expect other-dir-fetches-and-pushes-over-https "0" "$(rewrites pushInsteadOf "$f")"

f="$tmp/env8"
run fail "$f" "$personal_dir" GHTOKEN_SYSTEM_GITCONFIG=/dev/null >/dev/null
expect no-token-keeps-ssh "no file" "$([ -e "$f" ] && echo file || echo 'no file')"

f="$tmp/env12"
run hang "$f" "$work_dir" XDG_CONFIG_HOME="$tmp/noconfig" WORKORG_FNOX="$fnox" GHTOKEN_FNOX="$fnox" GHTOKEN_SYSTEM_GITCONFIG=/dev/null >/dev/null
expect org-comes-from-fnox "export GH_TOKEN=fnox-work-tok" "$(grep GH_TOKEN "$f")"
expect fnox-org-is-rewritten "1" "$(rewrites 'url "https://github.com/acme/"' "$f")"

f="$tmp/env13"
out=$(run ok "$f" "$work_dir" XDG_CONFIG_HOME="$tmp/noconfig" GHTOKEN_SYSTEM_GITCONFIG=/dev/null)
expect missing-org-warns "ghtoken: no work org found, using the personal token" "$out"
expect missing-org-reads-personal-item "export GH_TOKEN=tok:op://Employee/gh pat/token" "$(sed 's/\\//g' "$f")"

[ "$failed" = 0 ] && echo "ghtoken: all tests pass"
exit "$failed"
