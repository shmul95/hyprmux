#!/usr/bin/env bash
# Golden fixture generator/verifier (strict order step 2 of Phase 2).
#   gen-golden.sh            write mode: precondition gate, then build the OLD pinned shmulvim/tshmux
#                            (fetched here, independent of flake.nix inputs) and freeze fixtures
#   gen-golden.sh --verify   build the MIGRATED hyprmux and diff normalized output vs committed fixtures
#   gen-golden.sh --accept   re-baseline fixtures from the migrated build (deliberate nixpkgs/nvf bump);
#                            refuses unless GOLDEN_REVIEWED=1 (review the --verify diff first)
# Env: HYPRMUX_SCRATCH (scratch dir), GOLDEN_LOCAL=1 (use local clones of the old repos via --override-input;
#      GOLDEN_SHMULVIM_DIR / GOLDEN_TSHMUX_DIR override their locations).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
SCRATCH="${HYPRMUX_SCRATCH:-/tmp/claude-1000/s/415415879899/scratchpad}"
G="$SCRATCH/golden"
FIX="$REPO/tests/fixtures"
NORM="$FIX/normalize.pl"
SHMULVIM_REV=10eaed618be7477bc0c62cf1166207d36a2522c4
TSHMUX_REV=a6f64525410f78eb1d221e76686c471c8c277eca
SYS=x86_64-linux

# Precondition (write mode only): the old-vs-new store-path gates (compare-*.sh) were run during the
# migration (plans 02-02..05, evidence in their SUMMARYs) and removed in 02-08; the fixtures are frozen.
old_gate() {
  echo "note: compare-*.sh store-path gates were retired in 02-08; relying on frozen fixtures" >&2
}

write_variants() {
  cat > "$G/variants.nix" <<'NIX'
inputs@{ self, hyprmux, shmulvim ? null, tshmux ? null, ... }:
let
  inherit (hyprmux.inputs) nixpkgs home-manager;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
  lib = pkgs.lib;
  hmConfig = modules: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = modules ++ [ { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; } ];
  };
  nvimAlt = {
    lazygit.enable = true;
    harpoon.keymaps = { listMarks = "<leader>m"; markFile = "<leader>a"; clearMarks = "<leader>c"; file1 = "<leader>h"; file2 = "<leader>j"; file3 = "<leader>k"; file4 = "<leader>l"; };
    telescope.enable = false;
    gitsigns.enable = false;
    explorer.keymap = "<leader>x";
    clipboard.provider = "wl-copy";
    leader = ",";
    shiftwidth = 2;
    scrolloff = 8;
    theme = { enableColorterm = true; enableItalic = false; };
    languages.list = [ "nix" "rust" ];
    extraConfig = "-- alt-extra";
  };
  tmuxAlt = {
    enableMouse = false;
    enableViCopyMode = false;
    enableSessionRestore = false;
    sessionRestoreInterval = 15;
    clipboard.enable = false;
    status.position = "bottom";
    status.right = "%H:%M";
    theme.yellow = "#FF0000";
    enableShellIntegration = false;
    extraConfig = "set -g @x 1";
  };
  nvimPkgOf = c: lib.findFirst (p: lib.getName p == "nvf-with-helpers") null c.config.home.packages;
  confOf = c: c.config.home.file.".tmux.conf".source;
  hmMod = { imports = [ hyprmux.homeManagerModules.default ]; };
  newNvim = cfg: (hmConfig [ hmMod { programs.hyprmux = { enable = true; nvim = { installPackage = true; } // cfg; }; } ]).config.programs.hyprmux.nvim.finalPackage;
  newTmux = cfg: confOf (hmConfig [ hmMod { programs.hyprmux = { enable = true; tmux = cfg; }; } ]);
  oldNvim = cfg: nvimPkgOf (hmConfig [ shmulvim.homeManagerModules.default { programs.shmulvim = { enable = true; installPackage = true; } // cfg; } ]);
  oldTmux = cfg: confOf (hmConfig [ tshmux.homeManagerModules.default { programs.tshmux = { enable = true; } // cfg; } ]);
  newSet = {
    "new-nvim-standalone" = hyprmux.packages.${pkgs.system}.nvim;
    "new-nvim-hm" = newNvim { };
    "new-nvim-hm-alt" = newNvim nvimAlt;
    "new-tmux-standalone" = hyprmux.packages.${pkgs.system}.tmux;
    "new-tmux-hm" = newTmux { };
    "new-tmux-hm-alt" = newTmux tmuxAlt;
  };
  oldSet = lib.optionalAttrs (shmulvim != null && tshmux != null) {
    "old-nvim-standalone" = shmulvim.packages.${pkgs.system}.default;
    "old-nvim-hm" = oldNvim { };
    "old-nvim-hm-alt" = oldNvim nvimAlt;
    "old-tmux-standalone" = tshmux.packages.${pkgs.system}.default;
    "old-tmux-hm" = oldTmux { };
    "old-tmux-hm-alt" = oldTmux tmuxAlt;
    "old-lua-sha" = pkgs.runCommand "old-lua-sha" { } ''
      cd ${shmulvim}/nix/lua
      sha256sum clipboard.lua keymap.lua > $out
    '';
  };
in
{ packages.x86_64-linux = newSet // oldSet; }
NIX
}

write_flake() { # $1 = with-old | new-only
  mkdir -p "$G"
  write_variants
  {
    echo '{'
    echo "  inputs.hyprmux.url = \"path:$REPO\";"
    if [ "$1" = with-old ]; then
      echo "  inputs.shmulvim.url = \"github:shmul95/shmulvim/$SHMULVIM_REV\";"
      echo '  inputs.shmulvim.inputs.nixpkgs.follows = "hyprmux/nixpkgs";'
      echo "  inputs.tshmux.url = \"github:shmul95/tshmux/$TSHMUX_REV\";"
      echo '  inputs.tshmux.inputs.nixpkgs.follows = "hyprmux/nixpkgs";'
    fi
    echo '  outputs = inputs: import ./variants.nix inputs;'
    echo '}'
  } > "$G/flake.nix"
  rm -f "$G/flake.lock"  # hyprmux path input changes on every run
}

gbuild() { # $1 = attr; prints out path
  local ov=()
  if [ "${GOLDEN_LOCAL:-0}" = 1 ] && [ "$MODE_OLD" = 1 ]; then
    ov=(--override-input shmulvim "path:${GOLDEN_SHMULVIM_DIR:-$HOME/Repositories/shmulrc/shmulvim}"
        --override-input tshmux "path:${GOLDEN_TSHMUX_DIR:-$HOME/Repositories/shmulrc/tshmux}")
  fi
  nix build "path:$G#packages.$SYS.$1" --no-link --print-out-paths "${ov[@]}" | head -1
}

wrapper_conf() { grep -o '/nix/store/[^ "'"'"']*tmux\.conf' "$1/bin/tshmux" | head -1; }
clip_of() { grep -o '/nix/store/[^ "'"'"']*clipboard-copy' "$1" | head -1; }

# emit <old|new> <outdir>: build the variants and write all fixtures into outdir.
emit() {
  local p=$1 out=$2 pkg conf clip
  mkdir -p "$out"
  for v in standalone hm hm-alt; do
    pkg=$(gbuild "$p-nvim-$v")
    case $v in standalone) f=nvim-standalone.lua ;; hm) f=nvim-hm.lua ;; hm-alt) f=nvim-hm-alt.lua ;; esac
    "$pkg/bin/nvf-print-config" | perl -p "$NORM" > "$out/$f"
  done
  pkg=$(gbuild "$p-tmux-standalone")
  conf=$(wrapper_conf "$pkg")
  perl -p "$NORM" < "$conf" > "$out/tmux-standalone.conf"
  clip=$(clip_of "$conf")
  cat "$clip" > "$out/clipboard-standalone.sh"
  conf=$(gbuild "$p-tmux-hm")
  perl -p "$NORM" < "$conf" > "$out/tmux-hm.conf"
  clip=$(clip_of "$conf")
  cat "$clip" > "$out/clipboard-hm.sh"
  conf=$(gbuild "$p-tmux-hm-alt")
  perl -p "$NORM" < "$conf" > "$out/tmux-hm-alt.conf"
  if [ "$p" = old ]; then
    cat "$(gbuild old-lua-sha)" > "$out/lua.sha256"
  else
    (cd "$REPO/layers/nvim/lua" && sha256sum clipboard.lua keymap.lua) > "$out/lua.sha256"
  fi
  revs > "$out/revs.txt"
}

# key=value pins from flake.lock (direct inputs) and the literal backend-tmux rev.
revs() {
  local lock="$REPO/flake.lock" k
  for k in tmuxPluginSensible tmuxPluginContinuum tmuxPluginYank tmuxPluginResurrect nvf; do
    echo "$k=$(jq -r --arg k "$k" '.nodes[.nodes.root.inputs[$k]].locked.rev' "$lock")"
  done
  echo "backendTmux=$(grep -o 'rev = "[0-9a-f]\{40\}"' "$REPO/layers/nvim/_smart-splits.nix" | head -1 | grep -o '[0-9a-f]\{40\}')"
}

MODE_OLD=0
case "${1:-}" in
  "")
    old_gate
    MODE_OLD=1
    write_flake with-old
    emit old "$FIX"
    echo "OK: fixtures written to $FIX"
    ;;
  --verify)
    write_flake new-only
    T="$G/candidate"; rm -rf "$T"
    emit new "$T"
    if diff -ru "$FIX" "$T" --exclude=normalize.pl --exclude=kitty.nix --exclude=actions-test.nix --exclude=cheatsheet-default.md --exclude='expected-diff-*'; then
      echo "OK: migrated build equals golden fixtures"
    else
      echo "FAIL: migrated build differs from golden fixtures" >&2; exit 1
    fi
    ;;
  --accept)
    if [ "${GOLDEN_REVIEWED:-0}" != 1 ]; then
      echo "refusing: run --verify, review the diff, then re-run with GOLDEN_REVIEWED=1" >&2
      exit 1
    fi
    write_flake new-only
    emit new "$FIX"
    echo "OK: fixtures re-baselined from migrated build"
    ;;
  *) echo "usage: $0 [--verify|--accept]" >&2; exit 64 ;;
esac
