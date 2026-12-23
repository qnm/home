# Writes the git config for work repos. It runs at activation, because the org
# name is not known when Nix builds.
dir="${XDG_CONFIG_HOME:-$HOME/.config}/git"

if ! org=$(workorg); then
  echo "workorg: no work org found, leaving the work git config as it is" >&2
  exit 0
fi

mkdir -p "$dir"
{
  printf '[url "git@github.com:%s/"]\n\tinsteadOf = "https://github.com/%s/"\n' "$org" "$org"
  printf '[core]\n\tsshCommand = "ssh -o IdentitiesOnly=yes -i ~/.ssh/github-amber.pub"\n'
} >"$dir/work.inc"
printf '[includeIf "gitdir:~/Developer/%s/"]\n\tpath = work.inc\n' "$org" >"$dir/work-org.inc"
