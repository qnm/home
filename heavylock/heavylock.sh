heavylock_tools='(^|[^[:alnum:]_-])(eslint|tsc|tsgo|jest|vitest|typecheck|lint|check|test)([^[:alnum:]_-]|$)'
heavylock_commit='^((-C|-c) +[^ ]+ +)*commit( |$)'

heavylock_run() {
  {
    "${heavylock_flock:-flock}" -w "${HEAVYLOCK_WAIT:-300}" 9 || true
    command "$@" 9>&-
  } 9>"$HOME/.cache/claude-heavy.lock"
}

heavylock_tool() {
  if [[ "$*" =~ $heavylock_tools ]]; then
    heavylock_run "$@"
  else
    command "$@"
  fi
}

git() {
  if [[ "$*" =~ $heavylock_commit ]]; then
    heavylock_run git "$@"
  else
    command git "$@"
  fi
}

eslint() { heavylock_tool eslint "$@"; }
tsc() { heavylock_tool tsc "$@"; }
tsgo() { heavylock_tool tsgo "$@"; }
jest() { heavylock_tool jest "$@"; }
vitest() { heavylock_tool vitest "$@"; }
pnpm() { heavylock_tool pnpm "$@"; }
npm() { heavylock_tool npm "$@"; }
npx() { heavylock_tool npx "$@"; }
yarn() { heavylock_tool yarn "$@"; }
bun() { heavylock_tool bun "$@"; }
bunx() { heavylock_tool bunx "$@"; }
fnm() { heavylock_tool fnm "$@"; }
make() { heavylock_tool make "$@"; }
