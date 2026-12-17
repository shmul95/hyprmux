#!/usr/bin/env bash
# Guard: foreign repos must stay untouched and hyprmux must not be pushed.
# Usage: guard.sh record | check
set -euo pipefail
SCRATCH="${HYPRMUX_SCRATCH:-/tmp/claude-1000/s/415415879899/scratchpad}"
R="$HOME/Repositories"
REPOS=(hosts spine shmulrc/zshmul shmulrc/shmulvim shmulrc/tshmux djinn.nvim vigil)
mkdir -p "$SCRATCH"

snapshot() { # $1 = suffix
  : > "$SCRATCH/foreign-status.$1"
  for r in "${REPOS[@]}"; do
    {
      echo "== $r"
      git -C "$R/$r" status --porcelain 2>&1 || true
      git -C "$R/$r" rev-parse HEAD 2>&1 || true
    } >> "$SCRATCH/foreign-status.$1"
  done
  git -C "$R/hyprmux" rev-parse '@{u}' 2>/dev/null > "$SCRATCH/upstream.$1" || echo none > "$SCRATCH/upstream.$1"
}

case "${1:-}" in
  record) snapshot before ;;
  check)
    snapshot after
    diff "$SCRATCH/foreign-status.before" "$SCRATCH/foreign-status.after"
    diff "$SCRATCH/upstream.before" "$SCRATCH/upstream.after"
    echo "guard: OK" ;;
  *) echo "usage: $0 record|check" >&2; exit 2 ;;
esac
