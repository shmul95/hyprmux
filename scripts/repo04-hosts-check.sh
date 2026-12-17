#!/usr/bin/env bash
# REPO-04: prove the hosts nixosConfiguration can consume hyprmux's modules without
# modifying hosts, and that the migrated modules reproduce the current tmux conf and
# nvim package (outPath equality, incl. bridged djinn/vigil extraConfig).
# Scratch flake outside any repo; path: inputs; no sudo, no switch.
# Usage: repo04-hosts-check.sh eval|build
set -euo pipefail

MODE=${1:-eval}
HOSTS=${HYPRMUX_HOSTS:-$HOME/Repositories/hosts}
HYPRMUX=${HYPRMUX_REPO:-$HOME/Repositories/hyprmux}
S=${HYPRMUX_SCRATCH:-/tmp/claude-1000/s/415415879899/scratchpad}/hosts-check
mkdir -p "$S"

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
    in {
      nixosConfigurations.baseline = base;
      nixosConfigurations.off = off;
      nixosConfigurations.on = on;
      probe = {
        baselineTmux = (hu base).home.file.".tmux.conf".source.outPath;
        onTmux = (hu on).home.file.".tmux.conf".source.outPath;
        baselineNvim = (lib.findFirst (p: lib.getName p == "nvf-with-helpers") null (hu base).home.packages).outPath;
        onNvim = (hu on).programs.hyprmux.nvim.finalPackage.outPath;
      };
    };
}
EOF
if ! cmp -s "$S/flake.nix.new" "$S/flake.nix" 2>/dev/null; then mv "$S/flake.nix.new" "$S/flake.nix"; else rm "$S/flake.nix.new"; fi

F="path:$S"
# path: inputs are locked by narHash: refresh the hyprmux node so the scratch flake
# always sees the current working tree (hosts stays locked as-is).
(cd "$S" && nix flake update hyprmux >/dev/null 2>&1) || true
tl() { echo "nixosConfigurations.$1.config.system.build.toplevel"; }

check_foreign_unchanged() {
  bash "$HYPRMUX/scripts/guard.sh" check
  echo "hosts/spine/zshmul/djinn.nvim/vigil git status unchanged"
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
      echo "$k baseline: $BV"; echo "$k on:       $OV"
      [ "$BV" = "$OV" ] || { echo "FAIL: $k outPath differs" >&2; exit 1; }
      echo "OK: $k outPath equal"
    done
    check_foreign_unchanged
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
    ;;
  *) echo "usage: $0 eval|build" >&2; exit 2 ;;
esac
