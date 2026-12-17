#!/usr/bin/env bash
# Manual drift check: fixture vs live hosts kitty.nix (read-only on hosts).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
live="${HOSTS:-$HOME/Repositories/hosts}/modules/home/kitty.nix"
fixture="$here/tests/fixtures/kitty.nix"

ext() {
  grep -oE 'clear_all_shortcuts *= *"[^"]*"|"ctrl\+shift\+[cv]" *= *"[^"]*"' "$1" \
    | sed -E 's/[[:space:]]+/ /g' | sort
}

if ! diff -u <(ext "$fixture") <(ext "$live"); then
  echo "DRIFT: $fixture differs from $live" >&2
  exit 1
fi
echo "no drift"
