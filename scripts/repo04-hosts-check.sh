#!/usr/bin/env bash
# REPO-04: prove the hosts nixosConfiguration can consume hyprmux's modules without
# modifying hosts. Scratch flake outside any repo; path: inputs; no sudo, no switch.
# Usage: repo04-hosts-check.sh eval|build
set -euo pipefail

MODE=${1:-eval}
HOSTS=${HYPRMUX_HOSTS:-$HOME/Repositories/hosts}
HYPRMUX=${HYPRMUX_REPO:-$HOME/Repositories/hyprmux}
S=${HYPRMUX_SCRATCH:-/tmp/claude-1000/s/415415879899/scratchpad}/hosts-check
mkdir -p "$S"

git -C "$HOSTS" status --porcelain > "$S/hosts-status.before"

# Recreate the scratch flake only when its content changes (keeps flake.lock stable).
cat > "$S/flake.nix.new" <<EOF
{
  inputs.hosts.url = "path:$HOSTS";
  inputs.hyprmux.url = "path:$HYPRMUX";
  inputs.hyprmux.inputs.nixpkgs.follows = "hosts/nixpkgs";

  outputs = { self, hosts, hyprmux, ... }:
    let
      base = hosts.nixosConfigurations.nixos;
      with' = enable: base.extendModules {
        modules = [
          hyprmux.nixosModules.default
          {
            home-manager.users.shmul95 = {
              imports = [ hyprmux.homeManagerModules.default ];
              programs.hyprmux.enable = enable;
            };
          }
        ];
      };
    in {
      nixosConfigurations.baseline = base;
      nixosConfigurations.off = with' false;
      nixosConfigurations.on = with' true;
    };
}
EOF
if ! cmp -s "$S/flake.nix.new" "$S/flake.nix" 2>/dev/null; then mv "$S/flake.nix.new" "$S/flake.nix"; else rm "$S/flake.nix.new"; fi

F="path:$S"
tl() { echo "nixosConfigurations.$1.config.system.build.toplevel"; }

check_hosts_unchanged() {
  git -C "$HOSTS" status --porcelain > "$S/hosts-status.after"
  diff "$S/hosts-status.before" "$S/hosts-status.after"
  echo "hosts git status unchanged"
}

case "$MODE" in
  eval)
    B=$(nix eval --raw "$F#$(tl baseline).drvPath")
    O=$(nix eval --raw "$F#$(tl off).drvPath")
    N=$(nix eval --raw "$F#$(tl on).drvPath")
    echo "baseline: $B"; echo "off:      $O"; echo "on:       $N"
    [ "$B" = "$O" ] || { echo "FAIL: baseline drv != off drv" >&2; exit 1; }
    echo "OK: baseline drv == off drv"
    [ "$B" != "$N" ] && echo "on differs from baseline (expected)"

    # Locate the generated tmux.conf and count the fragment.
    count() {
      local src
      src=$(nix build --impure --no-link --print-out-paths --expr \
        "(builtins.getFlake \"$F\").nixosConfigurations.$1.config.home-manager.users.shmul95.home.file.\".tmux.conf\".source") \
        || { echo "cannot realise tmux conf for $1" >&2; return 1; }
      grep -c "Alt-h/j/k/l = pane focus" "$src" || true
    }
    COFF=$(count off); CON=$(count on)
    echo "fragment count off=$COFF on=$CON"
    [ "$COFF" = 1 ] && [ "$CON" = 2 ] || { echo "FAIL: expected off=1 on=2" >&2; exit 1; }
    check_hosts_unchanged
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
    check_hosts_unchanged
    ;;
  *) echo "usage: $0 eval|build" >&2; exit 2 ;;
esac
