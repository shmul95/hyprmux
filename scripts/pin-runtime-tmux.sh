#!/usr/bin/env bash
# Runtime battery for the phase-5 pin / jump / capture / prune-hook binds (05-04).
# Throwaway `tmux -L` server + pty client, keys fired with `send-keys -K -c`.
# Never touches the user's tmux: private socket, own TMUX_TMPDIR, TMUX and
# HYPRLAND_INSTANCE_SIGNATURE stripped from every client invocation,
# kill-server in the EXIT trap.
#
# Usage: pin-runtime-tmux.sh <conf>
#   conf  rendered tmux conf; plugin `run-shell` loader lines are stripped into
#         a temp copy (no nvim: the @pane-is-vim scenario uses a flagged pane).
#   Env HYPRMUX_TMUX: the real tmux binary (default: `tmux` on PATH). Wrapper
#         scripts are refused (they would load the user's live conf).
# Swap scenarios, PATH-less and multi-pane cases are added in 05-05.
set -euo pipefail

[ $# = 1 ] || { echo "usage: $0 <conf>" >&2; exit 64; }
[ -f "$1" ] || { echo "conf '$1' not found" >&2; exit 64; }
SRC=$(readlink -f "$1")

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
TAILBIN=$(command -v tail)
SHBIN=$(command -v sh)
CATBIN=$(command -v cat)
SPATH="$(dirname "$TMUXBIN"):$(dirname "$TAILBIN"):$(dirname "$CATBIN")"

L="pin-$$-$(date +%s)"
L0=$L
TD=$(mktemp -d)
export TMUX_TMPDIR=$TD
[ -n "${TERM:-}" ] || export TERM=xterm
mkdir -p "$TD/home" "$TD/cwd" "$TD/cwd2"

CONF=$TD/battery.conf
grep -v '^run-shell' "$SRC" > "$CONF"
WRAP=$TD/wrap.conf
{
  echo "set -g default-shell $SHBIN"
  echo "set -g detach-on-destroy off"
  echo "source-file $CONF"
  # probe bind, only in the temp conf, never in the rendered one
  echo "bind -n M-F9 set -g @marker 1"
} > "$WRAP"

CLIENT_PID=""
CLIENT=""
cleanup() {
  if [ -n "$CLIENT_PID" ]; then
    kill "$CLIENT_PID" 2>/dev/null || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$CLIENT_PID" 2>/dev/null || break; sleep 0.1; done
    kill -9 "$CLIENT_PID" 2>/dev/null || true
  fi
  env -u TMUX "$TMUXBIN" -L "$L0" kill-server 2>/dev/null || true
  rm -rf "$TD"
}
trap cleanup EXIT

PANE_ENV="PATH='$SPATH' HOME='$TD/home' XDG_CONFIG_HOME='$TD/home/.config' XDG_DATA_HOME='$TD/home/.local/share' XDG_STATE_HOME='$TD/home/.local/state' XDG_CACHE_HOME='$TD/home/.cache'"

tmuxc() {
  env -u TMUX -u HYPRLAND_INSTANCE_SIGNATURE \
    PATH="$SPATH" HOME="$TD/home" \
    XDG_CONFIG_HOME="$TD/home/.config" XDG_DATA_HOME="$TD/home/.local/share" \
    XDG_STATE_HOME="$TD/home/.local/state" XDG_CACHE_HOME="$TD/home/.cache" \
    "$TMUXBIN" -L "$L" "$@"
}

start_server() { # $1 socket label, $2 PATH for the server environment
  env -u TMUX -u HYPRLAND_INSTANCE_SIGNATURE PATH="$2" HOME="$TD/home" \
    XDG_CONFIG_HOME="$TD/home/.config" XDG_DATA_HOME="$TD/home/.local/share" \
    XDG_STATE_HOME="$TD/home/.local/state" XDG_CACHE_HOME="$TD/home/.cache" \
    "$TMUXBIN" -L "$1" -f "$WRAP" new-session -d -s t -x 100 -y 30 -c "$TD/cwd"
}

attach_client() { # $1 socket label
  CLIENT_PID=""
  if command -v script >/dev/null 2>&1; then
    script -qfc "env -u TMUX -u HYPRLAND_INSTANCE_SIGNATURE $PANE_ENV '$TMUXBIN' -L $1 attach -t t" \
      /dev/null </dev/null >/dev/null 2>&1 &
    CLIENT_PID=$!
  else
    python3 -I - "$1" "$SPATH" "$TD/home" "$TMUXBIN" <<'PY' &
import os, pty, sys
pid, fd = pty.fork()
if pid == 0:
    for k in ("TMUX", "HYPRLAND_INSTANCE_SIGNATURE"):
        os.environ.pop(k, None)
    os.environ["PATH"] = sys.argv[2]
    os.environ["HOME"] = sys.argv[3]
    os.execv(sys.argv[4], [sys.argv[4], "-L", sys.argv[1], "attach", "-t", "t"])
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
}

start_server "$L" "$SPATH"
attach_client "$L"

FAILED=0
ok()   { echo "ok   [$1]: $2"; }
fail() { echo "FAIL [$1]: expected $2, observed $3" >&2; FAILED=1; }
info() { echo "info [$1]: $2"; }

expect() {
  local label=$1 want=$2 got=""; shift 2
  for _ in $(seq 1 "${EXPECT_N:-40}"); do
    got=$("$@" 2>/dev/null || true)
    [ "$got" = "$want" ] && { ok "$label" "$want"; return 0; }
    sleep 0.1
  done
  fail "$label" "$want" "$got"
}
# stable <label> <cmd...>: value read twice 0.5 s apart must not change
stable() {
  local label=$1 a b; shift
  a=$("$@" 2>/dev/null || true); sleep 0.5; b=$("$@" 2>/dev/null || true)
  [ "$a" = "$b" ] && ok "$label" "$a" || fail "$label" "$a" "$b"
}

key() { tmuxc send-keys -K -c "$CLIENT" "$1"; sleep 0.1; }
cur() { tmuxc list-clients -F '#{session_id}' | head -1; }
curname() { tmuxc list-clients -F '#{client_session}' | head -1; }
dp() { tmuxc display -p -t "$(cur)" "$1"; }
nwin() { tmuxc list-windows -t "$(cur)" | wc -l | tr -d ' '; }
wid() { tmuxc display -p -t "$1" '#{window_id}'; }
pinv() { tmuxc show -gqv "@hyprmux-pin-$1"; }
tbl() { tmuxc list-clients -F '#{client_key_table}' | head -1; }
swapstate() { tmuxc show -gqv @hyprmux-swap-a; tmuxc show -gqv @hyprmux-swap-b; }
marker() { tmuxc show -gqv @marker; }
armset() { tmuxc show -gqv "$1"; }

clear_pins() {
  local i
  for i in 0 1 2 3 4 5 6 7 8 9; do tmuxc set -gqu "@hyprmux-pin-$i"; done
  tmuxc set -gqu @hyprmux-swap-a; tmuxc set -gqu @hyprmux-swap-b; tmuxc set -gqu @marker
  tmuxc switch-client -c "$CLIENT" -T root
  sleep 2.2 # drain a stale capture expiry from the previous scenario
}
fresh() {
  local n=$1 w=${2:-1} i s
  SID=$(tmuxc new-session -d -P -F '#{session_id}' -s "$n" -c "$TD/cwd")
  for i in $(seq 2 "$w"); do tmuxc new-window -d -t "$SID:" -c "$TD/cwd"; done
  tmuxc select-window -t "$SID:0"
  tmuxc switch-client -c "$CLIENT" -t "$SID"
  for s in $(tmuxc list-sessions -F '#{session_id}'); do
    [ "$s" = "$SID" ] || tmuxc kill-session -t "$s" 2>/dev/null || true
  done
  clear_pins
}
mksess() { # $1 name, $2 windows
  local sid i
  sid=$(tmuxc new-session -d -P -F '#{session_id}' -s "$1" -c "$TD/cwd")
  for i in $(seq 2 "${2:-1}"); do tmuxc new-window -d -t "$sid:" -c "$TD/cwd"; done
  echo "$sid"
}
leak_pane() {
  rm -f "$TD/leak"
  tmuxc respawn-pane -k -t "$(cur)" "cat > $TD/leak"
  sleep 0.3
}
leaked() { cat "$TD/leak" 2>/dev/null || true; }
hint_has() { tmuxc show-messages -t "$CLIENT" 2>/dev/null | grep -cF -- "$1" || true; }

tmuxc set -g base-index 0

# ---------------------------------------------------------------- P1
echo "== P1 list-keys single binds (D9)"
fresh p1 1
for k in M-n M-s M-S M-q M-0 M-1 M-2 M-3 M-4 M-5 M-6 M-7 M-8 M-9; do
  expect "P1-$k-once" 1 bash -c "'$TMUXBIN' -L '$L' list-keys -T root | grep -c ' $k '"
done
n=$(tmuxc list-keys -T root | grep ' M-n ' | grep -c 'new-window' || true)
[ "$n" = 0 ] && ok P1-Mn-not-new-window 0 || fail P1-Mn-not-new-window 0 "$n"
n=$(tmuxc list-keys -T root | grep ' M-s ' | grep -c 'choose-tree' || true)
[ "$n" = 0 ] && ok P1-Ms-not-choose-tree 0 || fail P1-Ms-not-choose-tree 0 "$n"
n=$(tmuxc list-keys -T root | grep ' M-S ' | grep -c 'choose-tree -s' || true)
[ "$n" = 1 ] && ok P1-MS-choose-tree 1 || fail P1-MS-choose-tree 1 "$n"

# ---------------------------------------------------------------- P2
echo "== P2 pin + jump in session"
fresh p2 3
tmuxc select-window -t "$SID:1"; W1=$(wid "$SID:1")
key M-n; expect P2-capture hyprmux-pin tbl
key 3
expect P2-pinned "$W1" pinv 3
expect P2-root root tbl
tmuxc select-window -t "$SID:0"
key M-3
expect P2-jump "$W1" dp '#{window_id}'

# ---------------------------------------------------------------- P3
echo "== P3 jump across sessions"
fresh pa 2
A=$SID; WA=$(wid "$A:1")
tmuxc select-window -t "$A:1"
key M-n; key 4
expect P3-pinned "$WA" pinv 4
B=$(mksess pb 1)
tmuxc switch-client -c "$CLIENT" -t "$B"
expect P3-in-B "$B" cur
key M-4
expect P3-session "$A" cur
expect P3-window "$WA" dp '#{window_id}'
# awkward names, addressed by id
C=$(tmuxc new-session -d -P -F '#{session_id}' -s "pc d'e" -c "$TD/cwd")
tmuxc new-window -d -t "$C:" -c "$TD/cwd"
WC=$(wid "$C:1")
tmuxc select-window -t "$C:1"
tmuxc switch-client -c "$CLIENT" -t "$C"
key M-n; key 5
expect P3-q-pinned "$WC" pinv 5
tmuxc switch-client -c "$CLIENT" -t "$B"
key M-5
expect P3-q-session "$C" cur
expect P3-q-window "$WC" dp '#{window_id}'

# ---------------------------------------------------------------- P4
echo "== P4 empty slot"
fresh p4 2
tmuxc set -gqu @hyprmux-pin-8
S0=$(cur); W0=$(dp '#{window_id}')
key M-8
stable P4-session cur
expect P4-session-same "$S0" cur
expect P4-window-same "$W0" dp '#{window_id}'
expect P4-slot-empty "" pinv 8
h=$(hint_has 'pin: slot 8 is empty')
if [ "$h" -ge 1 ] 2>/dev/null; then ok P4-hint "$h"; else info P4-hint "show-messages has no hint (count=$h); hint text pinned by tmux-pin-render"; fi

# ---------------------------------------------------------------- P5
echo "== P5 re-pin / several slots"
fresh p5 2
W0=$(wid "$SID:0"); W1=$(wid "$SID:1")
tmuxc select-window -t "$SID:0"; key M-n; key 2
expect P5-first "$W0" pinv 2
tmuxc select-window -t "$SID:1"; key M-n; key 2
expect P5-moved "$W1" pinv 2
key M-n; key 5
expect P5-second-slot "$W1" pinv 5
expect P5-slot2-kept "$W1" pinv 2

# ---------------------------------------------------------------- P6
echo "== P6 closed-target clearing"
fresh p6 3
W2=$(wid "$SID:2")
tmuxc select-window -t "$SID:2"; key M-n; key 6
expect P6-pinned "$W2" pinv 6
tmuxc select-window -t "$SID:0"
tmuxc kill-window -t "$W2"
expect P6-cleared "" pinv 6
X=$(mksess px 2)
WX0=$(wid "$X:0"); WX1=$(wid "$X:1")
tmuxc set -g @hyprmux-pin-7 "$WX0"; tmuxc set -g @hyprmux-pin-9 "$WX1"
tmuxc kill-session -t "$X"
expect P6-sess-7 "" pinv 7
expect P6-sess-9 "" pinv 9
# move-window keeps the pin
Bm=$(mksess pm 1)
WM=$(wid "$SID:1")
tmuxc select-window -t "$SID:1"; key M-n; key 1
expect P6-move-pinned "$WM" pinv 1
tmuxc move-window -s "$WM" -t "$Bm:9"
sleep 0.5
expect P6-move-kept "$WM" pinv 1
tmuxc switch-client -c "$CLIENT" -t "$SID"
key M-1
expect P6-move-jump-session "$Bm" cur
expect P6-move-jump-window "$WM" dp '#{window_id}'
expect P6-hook-count 1 bash -c "'$TMUXBIN' -L '$L' show-hooks -g | grep -c 'window-unlinked\\[77\\]'"
tmuxc source-file "$WRAP"
expect P6-hook-count-reload 1 bash -c "'$TMUXBIN' -L '$L' show-hooks -g | grep -c 'window-unlinked\\[77\\]'"

# ---------------------------------------------------------------- P7
echo "== P7 capture cancel and no-leak"
fresh p7 1
leak_pane
key M-n; expect P7a-capture hyprmux-pin tbl
key Escape; expect P7a-root root tbl
key 5; key 6; key Enter
expect P7a-leak 56 leaked
leak_pane
key M-n; key x; expect P7b-root root tbl
key 7; key Enter
expect P7b-leak 7 leaked
leak_pane
key M-n; sleep 2.6
expect P7c-root root tbl
expect P7c-swap-clean "" swapstate
key 8; key Enter
expect P7c-leak 8 leaked
leak_pane
key M-s; key 1; sleep 2.6
expect P7d-root root tbl
expect P7d-swap-clean "" swapstate
leak_pane
key M-n; key 3
expect P7e-root root tbl
key 4; key Enter
expect P7e-leak 4 leaked

# ---------------------------------------------------------------- P8
echo "== P8 root keys inert during capture"
fresh p8 2
key M-F9; expect P8-control 1 marker
tmuxc set -gqu @marker
key M-n; key M-F9
sleep 0.5
expect P8-marker-unset "" marker
expect P8-root root tbl
W0=$(dp '#{window_id}')
key M-n; key M-H
sleep 0.5
expect P8-window-same "$W0" dp '#{window_id}'
expect P8-no-arm "" armset @hyprmux-arm-window-prev
expect P8-root2 root tbl
key M-n; key M-n
expect P8-second-cancels root tbl
expect P8-no-pin "" pinv 0

# ---------------------------------------------------------------- P9
echo "== P9 vim-flagged pane still jumps"
fresh p9 2
W1=$(wid "$SID:1")
tmuxc select-window -t "$SID:1"; key M-n; key 3
expect P9-pinned "$W1" pinv 3
tmuxc select-window -t "$SID:0"
tmuxc set -p -t "$(cur):0" @pane-is-vim 1 2>/dev/null || tmuxc set -p -t "$SID:0" @pane-is-vim 1
key M-3
expect P9-jump "$W1" dp '#{window_id}'
tmuxc set -pu -t "$SID:0" @pane-is-vim 2>/dev/null || true

fresh end 1
echo
if [ "$FAILED" = 0 ]; then echo "pin-runtime: all scenarios passed"; else echo "pin-runtime: FAILURES" >&2; fi
exit $FAILED
