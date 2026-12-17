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
  hm)
    # Cases evaluated via getFlake (same pins as the hyprmux lock): see scripts/compare-nvim-hm.nix
    HM_NIX="$PWD/scripts/compare-nvim-hm.nix"
    ev() { nix eval --raw --impure --expr "import $HM_NIX { repo = toString $PWD; case = \"$1\"; }"; }
    fail=0
    for c in default alt bridge; do
      OLD=$(ev "old-$c"); NEW=$(ev "new-$c")
      echo "[$c] old: $OLD"; echo "[$c] new: $NEW"
      if [ "$OLD" = "$NEW" ]; then echo "[$c] OK"; else echo "[$c] FAIL: outPath differs" >&2; fail=1; fi
    done
    MSG=$(ev collision 2>&1 || true)  # HM aborts evaluation with the failed assertion text
    echo "[collision] $MSG"
    case "$MSG" in
      *"bin/nvim would collide in home.packages"*) echo "[collision] OK" ;;
      *) echo "[collision] FAIL: assertion not raised" >&2; fail=1 ;;
    esac
    # NAV-03 on the HM build
    NEWP=$(nix build --impure --no-link --print-out-paths --expr "import $HM_NIX { repo = toString $PWD; case = \"pkg-default\"; }")
    T=$(mktemp -d)
    for pair in h:left j:down k:up l:right; do
      k=${pair%%:*}; d=${pair##*:}
      GOT=$(HOME=$T XDG_DATA_HOME=$T/d XDG_STATE_HOME=$T/s XDG_CACHE_HOME=$T/c XDG_CONFIG_HOME=$T/cfg \
        "$NEWP/bin/nvim" --headless "+lua io.write(vim.fn.maparg('<A-$k>','i'))" +q 2>&1)
      WANT="<Esc><Cmd>lua require('smart-splits').move_cursor_$d()<CR>"
      if [ "$GOT" = "$WANT" ]; then echo "[nav] <A-$k> OK"; else echo "[nav] <A-$k> FAIL: got '$GOT'" >&2; fail=1; fi
    done
    rm -rf "$T"
    if [ "$fail" = 0 ]; then echo "OK: hm gate passed"; else echo "FAIL: hm gate" >&2; exit 1; fi
    ;;
  *) echo "usage: $0 standalone|hm" >&2; exit 64 ;;
esac
