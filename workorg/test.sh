#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failed=0

mkdir -p "$tmp/bin" "$tmp/home/.config"
printf '#!/bin/sh\nexec bash -euo pipefail "%s"\n' "$root/workorg/workorg.sh" >"$tmp/bin/workorg"
cat >"$tmp/bin/fnox" <<'EOF'
#!/bin/sh
case "$*" in
"-c ${XDG_CONFIG_HOME:-$HOME/.config}/fnox/config.toml get GH_WORK_ORG") echo acme ;;
"get GH_WORK_ORG") [ -f fnox.toml ] && echo repo-org ;;
*) exit 44 ;;
esac
EOF
chmod +x "$tmp/bin/workorg" "$tmp/bin/fnox"
ln -s "$(command -v timeout)" "$tmp/bin/timeout"

run() {
  env -i HOME="$tmp/home" PATH="$tmp/bin:/usr/bin:/bin" WORKORG_FNOX=/usr/bin/false "$@" 2>&1 || echo "exit $?"
}

expect() {
  local name=$1 want=$2 got=$3
  [ "$got" = "$want" ] && return
  echo "FAIL $name: wanted '$want', got '$got'"
  failed=1
}

expect nothing-stored "exit 1" "$(run workorg)"
expect reads-fnox "acme" "$(run WORKORG_FNOX="$tmp/bin/fnox" workorg)"
mkdir "$tmp/repo"
touch "$tmp/repo/fnox.toml"
expect ignores-the-fnox-toml-of-a-repo "acme" "$(cd "$tmp/repo" && run WORKORG_FNOX="$tmp/bin/fnox" workorg)"

echo file-org >"$tmp/home/.config/work-org"
expect reads-the-file "file-org" "$(run workorg)"
expect fnox-beats-the-file "acme" "$(run WORKORG_FNOX="$tmp/bin/fnox" workorg)"

echo 'bad/name"' >"$tmp/home/.config/work-org"
expect rejects-a-bad-name "exit 1" "$(run workorg)"
rm "$tmp/home/.config/work-org"

# The git config, loaded the way home-manager loads it: an include in ~/.gitconfig.
run WORKORG_FNOX="$tmp/bin/fnox" bash -euo pipefail "$root/workorg/gitconfig.sh"
printf '[include]\n\tpath = ~/.config/git/work-org.inc\n' >"$tmp/home/.gitconfig"
for repo in Developer/acme/repo other; do
  git init -q "$tmp/home/$repo"
  git -C "$tmp/home/$repo" config remote.origin.url https://github.com/acme/x
done
url_in() { run GIT_CONFIG_SYSTEM=/dev/null git -C "$tmp/home/$1" remote get-url origin; }
expect work-repo-uses-ssh "git@github.com:acme/x" "$(url_in Developer/acme/repo)"
expect other-repo-is-unchanged "https://github.com/acme/x" "$(url_in other)"

out=$(run bash -euo pipefail "$root/workorg/gitconfig.sh")
expect no-org-warns "workorg: no work org found, leaving the work git config as it is" "$out"
expect no-org-keeps-the-config "git@github.com:acme/x" "$(url_in Developer/acme/repo)"

settings() { jq -c --arg org "$1" -f "$root/claude-code/add-work-org.jq" <<<'{"a":1}'; }
expect settings-name-the-org '{"a":1,"sandbox":{"filesystem":{"allowWrite":["~/Developer/acme"]}},"extraKnownMarketplaces":{"growth-skills":{"source":{"source":"github","repo":"acme/growth-skills"}}}}' "$(settings acme)"
expect settings-without-an-org '{"a":1}' "$(settings '')"
last_org() { jq -r '.extraKnownMarketplaces."growth-skills".source.repo // "" | split("/")[0] // ""'; }
expect last-org-is-recovered "acme" "$(settings acme | last_org)"
expect no-last-org "" "$(echo '{}' | last_org)"

[ "$failed" = 0 ] && echo "workorg: all tests pass"
exit "$failed"
