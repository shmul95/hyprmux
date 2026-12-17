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
  hm)
    # Cases evaluated via getFlake: see scripts/compare-tmux-hm.nix
    HM_NIX="$PWD/scripts/compare-tmux-hm.nix"
    ev() { nix eval --raw --impure --expr "import $HM_NIX { repo = toString $PWD; case = \"$1\"; }"; }
    fail=0
    for c in default pkg alt bridge; do
      OLD=$(ev "old-$c"); NEW=$(ev "new-$c")
      echo "[$c] old: $OLD"; echo "[$c] new: $NEW"
      if [ "$OLD" = "$NEW" ]; then echo "[$c] OK"; else echo "[$c] FAIL: outPath differs" >&2; fail=1; fi
    done
    MSG=$(ev collision 2>&1 || true)  # HM aborts evaluation with the failed assertion text
    echo "[collision] $MSG"
    case "$MSG" in
      *"would collide"*) echo "[collision] OK" ;;
      *) echo "[collision] FAIL: assertion not raised" >&2; fail=1 ;;
    esac
    # focus block present exactly once in the new HM conf
    F=$(nix build --impure --no-link --print-out-paths --expr "import $HM_NIX { repo = toString $PWD; case = \"new-default-file\"; }")
    n=$(grep -c '^# Alt-h/j/k/l = pane focus' "$F")
    if [ "$n" = 1 ]; then echo "[focus] once OK"; else echo "[focus] FAIL: count $n" >&2; fail=1; fi
    if [ "$fail" = 0 ]; then echo "OK: hm gate passed"; else echo "FAIL: hm gate" >&2; exit 1; fi
    ;;
  *) echo "usage: $0 standalone|hm" >&2; exit 64 ;;
esac
