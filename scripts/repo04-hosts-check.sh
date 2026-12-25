#!/usr/bin/env bash
# REPO-04: prove the hosts nixosConfiguration can consume hyprmux's modules without
# modifying hosts. Phase 4 changed the tmux conf and the nvim init on purpose (D8), so the
# proof is no longer byte equality but INTENDED-CHANGE equality:
#   eval   * baseline toplevel drvPath == off drvPath (hyprmux disabled is a no-op);
#          * the `on` tmux conf and nvim init differ from `baseline` ONLY in the intended
#            phase-4 and phase-5 lines: the normalized changed-line list (scripts/diff-lines.sh) must equal
#            the persisted expected list as a multiset (tmux: the union of expected-diff-*-tmux.txt of phases 4 and 5;
#            nvim: the union of expected-diff-*-nvim.txt of this phase). Any other line fails.
#          * self-invalidating positive control (T-04-17) on EVERY run before the verdict:
#            a bogus line in a copy of the expected file, a bogus line in a copy of the
#            observed list and a dropped expected line must each make the gate FAIL.
#   build  off and on system toplevels build (nixos-rebuild build / nix build fallback);
#          build only, never test/switch, never sudo.
# Scratch flake outside any repo; path: inputs; no sudo, no switch.
# Usage: repo04-hosts-check.sh eval|build
# Env: HYPRMUX_HOSTS (default ~/Repositories/hosts), HYPRMUX_REPO, HYPRMUX_SCRATCH.
set -euo pipefail

MODE=${1:-eval}
HOSTS=${HYPRMUX_HOSTS:-$HOME/Repositories/hosts}
HYPRMUX=${HYPRMUX_REPO:-$HOME/Repositories/hyprmux}
S=${HYPRMUX_SCRATCH:-/tmp/claude-1000/s/415415879899/scratchpad}/hosts-check
NORM="$HYPRMUX/tests/fixtures/normalize.pl"
DIFFL="$HYPRMUX/scripts/diff-lines.sh"
mkdir -p "$S"
SECONDS=0

# Snapshot hosts, spine, zshmul, djinn.nvim, vigil (and others) before.
bash "$HYPRMUX/scripts/guard.sh" record

# Recreate the scratch flake only when its content changes (keeps flake.lock stable).
cat > "$S/flake.nix.new" <<EOF
{
  inputs.hosts.url = "path:$HOSTS";
  inputs.hyprmux.url = "path:$HYPRMUX";
  inputs.hyprmux.inputs.nixpkgs.follows = "hosts/nixpkgs";

  outputs = { self, hosts, hyprmux, ... }:
    let
      base = hosts.nixosConfigurations.nixos;
      off = base.extendModules {
        modules = [
          hyprmux.nixosModules.default
          { home-manager.users.shmul95 = {
              imports = [ hyprmux.homeManagerModules.default ];
              programs.hyprmux.enable = false;
            }; }
        ];
      };
      # Options mirrored explicitly from programs.shmulvim / programs.tshmux.
      # extraConfig is deliberately NOT copied: the bridge must supply djinn and vigil text.
      on = base.extendModules {
        modules = [
          hyprmux.nixosModules.default
          { home-manager.users.shmul95 = { config, lib, ... }: {
              imports = [ hyprmux.homeManagerModules.default ];
              programs.hyprmux = {
                enable = true;
                nvim = let o = config.programs.shmulvim; in {
                  installPackage = true;
                  clipboard = { inherit (o.clipboard) enable provider register; };
                  inherit (o) leader shiftwidth scrolloff;
                  theme = { inherit (o.theme) name enableItalic enableColorterm; };
                  languages = { inherit (o.languages) list enableTreesitter; };
                  lazygit = { inherit (o.lazygit) enable keymap direction; };
                  harpoon = { inherit (o.harpoon) enable keymaps; };
                  telescope = { inherit (o.telescope) enable keymaps; };
                  gitsigns = { inherit (o.gitsigns) enable; };
                  explorer = { inherit (o.explorer) enable keymap; };
                };
                tmux = let o = config.programs.tshmux; in {
                  inherit (o) installPackage setAsDefaultTmux enableShellIntegration
                    defaultShellCommand enableMouse enableViCopyMode enableSessionRestore
                    sessionRestoreInterval;
                  clipboard = { inherit (o.clipboard) enable; };
                  status = { inherit (o.status) position left right; };
                  theme = { inherit (o.theme) yellow black grayLight grayMedium grayDark; };
                };
              };
              programs.tshmux.enable = lib.mkForce false;
              programs.shmulvim.installPackage = lib.mkForce false;
            }; }
        ];
      };
      hu = c: c.config.home-manager.users.shmul95;
      lib = base.pkgs.lib;
      baselineNvim = lib.findFirst (p: lib.getName p == "nvf-with-helpers") null (hu base).home.packages;
      onNvim = (hu on).programs.hyprmux.nvim.finalPackage;
      # Buildable copies of the four compared files (runCommand so a derivation OR a plain
      # store path both work as a source); the nvim init is printed by nvf-print-config as in
      # the golden pipeline.
      confFile = name: src: base.pkgs.runCommand name { } "cp \${src} \$out";
      nvfPrint = name: pkg: base.pkgs.runCommand name { } ''
        \${pkg}/bin/nvf-print-config > \$out
      '';
    in {
      nixosConfigurations.baseline = base;
      nixosConfigurations.off = off;
      nixosConfigurations.on = on;
      # Informational outPaths (the nvim/tmux on paths differ from baseline since phase 4).
      probe = {
        baselineTmux = (hu base).home.file.".tmux.conf".source.outPath;
        onTmux = (hu on).home.file.".tmux.conf".source.outPath;
        baselineNvim = baselineNvim.outPath;
        onNvim = onNvim.outPath;
      };
      probeFiles = {
        baselineTmuxFile = confFile "baseline-tmux.conf" (hu base).home.file.".tmux.conf".source;
        onTmuxFile = confFile "on-tmux.conf" (hu on).home.file.".tmux.conf".source;
        baselineNvimInit = nvfPrint "baseline-nvim-init.lua" baselineNvim;
        onNvimInit = nvfPrint "on-nvim-init.lua" onNvim;
      };
    };
}
EOF
# The heredoc is unquoted for $HOSTS/$HYPRMUX only; the nix \${src} / \$out escapes above
# become literal ${src} / $out in the flake.
if ! cmp -s "$S/flake.nix.new" "$S/flake.nix" 2>/dev/null; then mv "$S/flake.nix.new" "$S/flake.nix"; else rm "$S/flake.nix.new"; fi

F="path:$S"
# path: inputs are locked by narHash: refresh BOTH path nodes so the scratch flake always sees
# the current working trees. A stale narHash is a hard NAR-hash-mismatch error (the user edits
# hosts in parallel), and re-locking `hosts` keeps its GitHub inputs pinned by hosts' own
# flake.lock (verified: children follow the child's lock file).
(cd "$S" && nix flake update hyprmux hosts >/dev/null 2>"$S/flake-update.err") \
  || { echo "warn: nix flake update failed; continuing with the existing lock" >&2; tail -3 "$S/flake-update.err" >&2 || true; }
tl() { echo "nixosConfigurations.$1.config.system.build.toplevel"; }

check_foreign_unchanged() {
  bash "$HYPRMUX/scripts/guard.sh" check
  echo "hosts/spine/zshmul/djinn.nvim/vigil git status unchanged"
}

# gate_lines <observed> <expected>: EXACT comparison of the +/- line lists. Both sides are
# sorted (hunk order cannot matter) but NOT de-duplicated: a repeated line must repeat on
# both sides (multiset). No wildcards, no partial matches. Prints the offending lines and
# returns non-zero on any mismatch in either direction (T-04-17).
gate_lines() {
  local o e
  o=$(LC_ALL=C sort "$1"); e=$(LC_ALL=C sort "$2")
  [ -s "$2" ] || { echo "gate: expected list $2 is empty" >&2; return 1; }
  [ "$o" = "$e" ] && return 0
  echo "---- gate mismatch: expected $2 (-) vs observed $1 (+), sorted" >&2
  { diff -u <(printf '%s\n' "$e") <(printf '%s\n' "$o") || true; } | sed -n '3,$p' >&2
  return 1
}

# positive_control <family> <observed> <expected>: the gate must reject three corrupted inputs,
# otherwise the real verdict below cannot be trusted (T-04-17). Runs before the verdict.
positive_control() {
  local fam=$1 obs=$2 exp=$3 d="$S/ctl-$1" c bogus
  bogus='+bind -n M-Z hyprmux-positive-control'
  rm -rf "$d"; mkdir -p "$d"
  cp "$exp" "$d/bogus-expected.txt"; printf '%s\n' "$bogus" >> "$d/bogus-expected.txt"
  cp "$obs" "$d/bogus-observed.txt"; printf '%s\n' "$bogus" >> "$d/bogus-observed.txt"
  head -n -1 "$exp" > "$d/dropped-line.txt"
  cmp -s "$d/dropped-line.txt" "$exp" && { echo "positive-control: dropped-line copy is identical to $exp" >&2; exit 1; }
  cmp -s "$d/bogus-observed.txt" "$obs" && { echo "positive-control: bogus-observed copy is identical" >&2; exit 1; }
  for c in bogus-expected bogus-observed dropped-line; do
    case $c in
      bogus-expected) gate_lines "$obs" "$d/$c.txt" >/dev/null 2>&1 && { echo "positive-control: gate DID NOT reject $c ($fam)" >&2; exit 1; } ;;
      bogus-observed) gate_lines "$d/$c.txt" "$exp" >/dev/null 2>&1 && { echo "positive-control: gate DID NOT reject $c ($fam)" >&2; exit 1; } ;;
      dropped-line)   gate_lines "$obs" "$d/$c.txt" >/dev/null 2>&1 && { echo "positive-control: gate DID NOT reject $c ($fam)" >&2; exit 1; } ;;
    esac
  done
  echo "positive-control: gate rejects bogus-expected, bogus-observed, dropped-line ($fam)"
}

# expected list for nvim = UNION of this phase's sidecars (04-02 windowNav lines + 04-03
# smart-splits at_edge line), as a sorted multiset; sidecars must not share a line (a shared
# line would be counted twice), so an overlap is refused loudly. Nothing is retyped here.
expected_nvim() {
  local f g ov files=()
  shopt -s nullglob
  files=("$HYPRMUX"/tests/fixtures/expected-diff-*-nvim.txt)
  shopt -u nullglob
  [ "${#files[@]}" -gt 0 ] || { echo "FAIL: no expected-diff-*-nvim.txt sidecars found" >&2; exit 1; }
  cat "${files[@]}" | LC_ALL=C sort > "$S/expected-nvim.txt"
  for f in "${files[@]}"; do
    for g in "${files[@]}"; do
      [ "$f" \< "$g" ] || continue
      # captured output, not `comm | grep -q` (SIGPIPE + pipefail could hide an overlap)
      ov=$(comm -12 <(LC_ALL=C sort -u "$f") <(LC_ALL=C sort -u "$g"))
      [ -z "$ov" ] || { echo "FAIL: nvim expected sidecars overlap: $f / $g" >&2; exit 1; }
    done
  done
  echo "$S/expected-nvim.txt"
}

# expected list for tmux = UNION of all expected-diff-*-tmux.txt sidecars (phase 4 nav/focus lines,
# phase 5 pin/swap lines), same multiset + pairwise-overlap guard as expected_nvim.
expected_tmux() {
  local f g ov files=()
  shopt -s nullglob
  files=("$HYPRMUX"/tests/fixtures/expected-diff-*-tmux.txt)
  shopt -u nullglob
  [ "${#files[@]}" -gt 0 ] || { echo "FAIL: no expected-diff-*-tmux.txt sidecars found" >&2; exit 1; }
  cat "${files[@]}" | LC_ALL=C sort > "$S/expected-tmux.txt"
  for f in "${files[@]}"; do
    for g in "${files[@]}"; do
      [ "$f" \< "$g" ] || continue
      # captured output, not `comm | grep -q` (SIGPIPE + pipefail could hide an overlap)
      ov=$(comm -12 <(LC_ALL=C sort -u "$f") <(LC_ALL=C sort -u "$g"))
      [ -z "$ov" ] || { echo "FAIL: tmux expected sidecars overlap: $f / $g" >&2; exit 1; }
    done
  done
  echo "$S/expected-tmux.txt"
}

# compare <family> <baselineAttr> <onAttr> <expectedFile>: build both files, normalize,
# extract the observed list, run the positive control, then the real gate.
compare() {
  local fam=$1 ba=$2 oa=$3 exp=$4 BV OV
  BV=$(nix build --no-link --print-out-paths "$F#probeFiles.$ba")
  OV=$(nix build --no-link --print-out-paths "$F#probeFiles.$oa")
  echo "$fam baseline file: $BV"; echo "$fam on file:       $OV"
  perl -p "$NORM" < "$BV" > "$S/norm-baseline-$fam"
  perl -p "$NORM" < "$OV" > "$S/norm-on-$fam"
  { diff -u "$S/norm-baseline-$fam" "$S/norm-on-$fam" > "$S/observed-$fam.diff" || true; }
  bash "$DIFFL" "$S/norm-baseline-$fam" "$S/norm-on-$fam" > "$S/observed-$fam.txt"
  echo "$fam observed +/- lines: $(wc -l < "$S/observed-$fam.txt")  expected: $(wc -l < "$exp")  (hunks: $S/observed-$fam.diff)"
  positive_control "$fam" "$S/observed-$fam.txt" "$exp"
  if ! gate_lines "$S/observed-$fam.txt" "$exp"; then
    echo "FAIL: $fam hosts diff has lines outside the expected list (or lacks expected lines) - a finding, not to be whitelisted" >&2
    exit 1
  fi
  echo "OK: $fam hosts diff == expected phase-4/5 lines ($exp)"
}

case "$MODE" in
  eval)
    B=$(nix eval --raw "$F#$(tl baseline).drvPath")
    O=$(nix eval --raw "$F#$(tl off).drvPath")
    echo "baseline: $B"; echo "off:      $O"
    [ "$B" = "$O" ] || { echo "FAIL: baseline drv != off drv" >&2; exit 1; }
    echo "OK: baseline drv == off drv"
    for k in Tmux Nvim; do
      BV=$(nix eval --raw "$F#probe.baseline$k")
      OV=$(nix eval --raw "$F#probe.on$k")
      echo "$k baseline outPath: $BV"; echo "$k on outPath:       $OV (informational; differs since phase 4)"
    done
    EXPTMUX=$(expected_tmux)
    EXPNVIM=$(expected_nvim)
    echo "tmux expected: union of expected-diff-*-tmux.txt ($(wc -l < "$EXPTMUX") lines)"
    echo "nvim expected: union of $(ls "$HYPRMUX"/tests/fixtures/expected-diff-*-nvim.txt | xargs -n1 basename | tr '\n' ' ') ($(wc -l < "$EXPNVIM") lines)"
    compare tmux baselineTmuxFile onTmuxFile "$EXPTMUX"
    compare nvim baselineNvimInit onNvimInit "$EXPNVIM"
    echo "---- observed tmux hunks (normalized, on vs baseline):"; cat "$S/observed-tmux.diff"
    echo "---- observed nvim hunks (normalized, on vs baseline):"; cat "$S/observed-nvim.diff"
    check_foreign_unchanged
    echo "eval: OK (${SECONDS}s)"
    ;;
  build)
    build() {
      if nixos-rebuild build --flake "$F#$1" --no-link; then
        echo "nixos-rebuild build $1: ok"
      else
        echo "nixos-rebuild failed for $1; fallback to nix build" >&2
        nix build "$F#$(tl "$1")" --no-link
        echo "nix build fallback $1: ok"
      fi
    }
    build off
    build on
    check_foreign_unchanged
    echo "build: OK (${SECONDS}s)"
    ;;
  *) echo "usage: $0 eval|build" >&2; exit 2 ;;
esac
