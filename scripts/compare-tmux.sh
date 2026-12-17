#!/usr/bin/env bash
# Transitional gate: new in-repo tmux build vs the old tshmux input.
# PRIMARY: conf text and wrapper script (conf path normalised) byte-identical.
# SECONDARY (reported only): outPath equality.
# Usage: compare-tmux.sh standalone | hm
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  standalone)
    NEW=$(nix build .#tmux --no-link --print-out-paths)
    OLD=$(nix build --impure --no-link --print-out-paths --expr '(builtins.getFlake (toString ./.)).inputs.tshmux.packages.x86_64-linux.default')
    echo "old: $OLD"; echo "new: $NEW"
    conf() { grep -o '/nix/store/[^ "'"'"']*tmux\.conf' "$1/bin/tshmux" | head -1; }
    OC=$(conf "$OLD"); NC=$(conf "$NEW")
    echo "old conf: $OC"; echo "new conf: $NC"
    cmp "$OC" "$NC" || { echo "FAIL: conf text differs" >&2; exit 1; }
    cmp <(sed "s#$OC#@CONF@#g" "$OLD/bin/tshmux") <(sed "s#$NC#@CONF@#g" "$NEW/bin/tshmux") \
      || { echo "FAIL: wrapper differs" >&2; exit 1; }
    echo "OK: conf text and wrapper identical"
    if [ "$OLD" = "$NEW" ]; then echo "outPath: equal"; else echo "outPath: differs (naming only)"; fi
    ;;
  hm) echo "hm mode: added in plan 05" >&2; exit 2 ;;
  *) echo "usage: $0 standalone|hm" >&2; exit 64 ;;
esac
