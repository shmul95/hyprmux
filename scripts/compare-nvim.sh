#!/usr/bin/env bash
# Transitional gate: new in-repo nvim build must have the same outPath as the old shmulvim input.
# Usage: compare-nvim.sh standalone | hm
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  standalone)
    NEW=$(nix eval --raw .#packages.x86_64-linux.nvim.outPath)
    OLD=$(nix eval --raw --impure --expr '(builtins.getFlake (toString ./.)).inputs.shmulvim.packages.x86_64-linux.default.outPath')
    echo "old: $OLD"; echo "new: $NEW"
    if [ "$OLD" = "$NEW" ]; then echo "OK: store-path identical"; else echo "FAIL: outPath differs" >&2; exit 1; fi
    ;;
  hm) echo "hm mode: added in plan 04" >&2; exit 2 ;;
  *) echo "usage: $0 standalone|hm" >&2; exit 64 ;;
esac
