#!/usr/bin/env bash
# Runtime test for the tmux structural renderer (03-03, LAYER-02/LAYER-03).
# Starts a throwaway `tmux -L` server plus a pty client, fires the fixture key
# M-F9 with send-keys -K, and asserts the ownership contract:
#   own     -> the command always runs (env set or unset)
#   guarded -> silent when HYPRLAND_INSTANCE_SIGNATURE is set, runs when unset
# Never touches the user's tmux server: private socket, own TMUX_TMPDIR,
# TMUX/HYPRLAND_INSTANCE_SIGNATURE stripped from every client invocation,
# kill-server in the EXIT trap.
#
# Usage: layer-runtime-tmux.sh <conf-with-fixture> <own|guarded>
#
# Empirical finding (tmux 3.8, 2026-12-18): if-shell children see the tmux
# session environment, so the variable is toggled with `set-environment -t t`
# -- the same place `update-environment` writes when a client attaches with
# the variable present. Global (`set-environment -g`) is also visible; the
# session environment is the mechanism the generated conf actually feeds.
set -euo pipefail

[ $# = 2 ] || { echo "usage: $0 <conf> <own|guarded>" >&2; exit 64; }
CONF=$1
MODE=$2
case "$MODE" in
  own|guarded) ;;
  *) echo "$0: mode must be 'own' or 'guarded'" >&2; exit 64 ;;
esac

# Resolve explicitly (04-REVIEW WR-04) and refuse wrapper scripts such as
# tshmux (`exec tmux -f <live conf> "$@"`): tmux loads EVERY -f file, so the
# throwaway server would also load the user's live conf. Same guard as
# nav-runtime-tmux.sh; the Nix check has pkgs.tmux on PATH and is unaffected.
if [ -n "${HYPRMUX_TMUX:-}" ]; then
  TMUXBIN=$HYPRMUX_TMUX
  [ -f "$TMUXBIN" ] && [ -x "$TMUXBIN" ] \
    || { echo "HYPRMUX_TMUX='$TMUXBIN' is not an executable file" >&2; exit 64; }
else
  TMUXBIN=$(command -v tmux) \
    || { echo "no tmux on PATH; set HYPRMUX_TMUX=<real tmux binary>" >&2; exit 64; }
fi
if [ "$(head -c 2 "$TMUXBIN" 2>/dev/null)" = '#!' ]; then
  echo "FAIL: '$TMUXBIN' is a wrapper script; set HYPRMUX_TMUX to the real tmux binary" >&2
  exit 64
fi

MARKER=/tmp/hyprmux-fixture-marker
VAR=HYPRLAND_INSTANCE_SIGNATURE
L="hm-$$-$(date +%s)"
TD=$(mktemp -d)
export TMUX_TMPDIR=$TD
[ -n "${TERM:-}" ] || export TERM=xterm
rm -f "$MARKER"

CLIENT_PID=""
cleanup() {
  if [ -n "$CLIENT_PID" ]; then kill "$CLIENT_PID" 2>/dev/null || true; fi
  env -u TMUX "$TMUXBIN" -L "$L" kill-server 2>/dev/null || true
  rm -rf "$TD"
}
trap cleanup EXIT

tmuxc() { env -u TMUX -u HYPRLAND_INSTANCE_SIGNATURE "$TMUXBIN" -L "$L" "$@"; }

env -u TMUX -u HYPRLAND_INSTANCE_SIGNATURE "$TMUXBIN" -L "$L" -f "$CONF" \
  new-session -d -s t -x 80 -y 24

# pty client: util-linux script; python3 -I pty.fork helper when missing.
if command -v script >/dev/null 2>&1; then
  script -qfc "env -u TMUX -u HYPRLAND_INSTANCE_SIGNATURE $TMUXBIN -L $L attach -t t" \
    /dev/null </dev/null >/dev/null 2>&1 &
  CLIENT_PID=$!
else
  python3 -I - "$L" "$TMUXBIN" <<'PY' &
import os, pty, sys

pid, fd = pty.fork()
if pid == 0:
    for k in ("TMUX", "HYPRLAND_INSTANCE_SIGNATURE"):
        os.environ.pop(k, None)
    os.execv(sys.argv[2], [sys.argv[2], "-L", sys.argv[1], "attach", "-t", "t"])
try:
    while True:
        if not os.read(fd, 1024):
            break
except OSError:
    pass
PY
  CLIENT_PID=$!
fi

CLIENT=""
for _ in $(seq 1 50); do
  CLIENT=$(tmuxc list-clients -F '#{client_name}' 2>/dev/null | head -1 || true)
  [ -n "$CLIENT" ] && break
  sleep 0.1
done
[ -n "$CLIENT" ] || { echo "FAIL: no pty client attached within 5s" >&2; exit 1; }

wait_marker() { # <= 3 s
  for _ in $(seq 1 30); do
    [ -f "$MARKER" ] && return 0
    sleep 0.1
  done
  return 1
}
env_set()   { tmuxc set-environment -t t "$VAR" x; }
env_unset() { tmuxc set-environment -u -t t "$VAR"; }

FAILED=0
check() { # $1 label, $2 expect: present|absent
  local label=$1 expect=$2 got
  rm -f "$MARKER"
  tmuxc send-keys -K -c "$CLIENT" M-F9
  if wait_marker; then got=present; else got=absent; fi
  if [ "$got" != "$expect" ]; then
    echo "FAIL [$MODE/$label]: expected $expect, observed $got" >&2
    FAILED=1
  else
    echo "ok   [$MODE/$label]: $got"
  fi
}

env_unset
check env-unset present

env_set
if [ "$MODE" = guarded ]; then check env-set absent; else check env-set present; fi

env_unset
check env-reset present

[ "$FAILED" = 0 ] || exit 1
echo "PASS: $MODE mode honours the runtime ownership contract"
