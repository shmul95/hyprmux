#!/usr/bin/env bash
# Runtime battery for the phase-4 tmux nav / arming / creation binds (04-03).
# Throwaway `tmux -L` server + pty client, keys fired with `send-keys -K -c`.
# Never touches the user's tmux: private socket, own TMUX_TMPDIR, TMUX and
# HYPRLAND_INSTANCE_SIGNATURE stripped from every client invocation, temp
# HOME/XDG for the repo-built nvim, kill-server in the EXIT trap.
#
# Usage: nav-runtime-tmux.sh <conf> <nvim-bin>
#   conf     rendered tmux conf; plugin `run-shell` loader lines are stripped
#            defensively into a temp copy (the dead plugin loaders must not
#            run - same convention as the tmux-listkeys check)
#   nvim-bin repo-built nvim, required (bin/nvim of packages.nvim / the HM
#            finalPackage). No fallback: the user's own nvim is never run.
#   Env HYPRMUX_TMUX: the real tmux binary (default: `tmux` on PATH). Wrapper
#            scripts are refused - see the check below.
#
# Timing contract: an arm expires ~1000 ms after the arming press (armMs in
# keys/actions.nix). Assertions therefore read the arm option FIRST with a
# bounded poll (the match doubles as proof the press was processed), then the
# negatives, and the create press follows well inside the window.
#
# The server runs with an explicit PATH (tmux + coreutils + the nvim bin dir):
# bare `tmux`/`tail`/`head` in run-shell/if-shell children and the bare `nvim`
# launched by S10 (passthrough) resolve through the server environment
# (documented assumption, exercised negatively by S12b with PATH=/nonexistent).
#
# Empirical notes (2026-12-20, tmux 3.8 probes):
#   - #{?@opt,1,0} reads 0 for an unset user option; `show -g @opt` fails.
#   - #{q:session_name} shell-quotes "$x" as \$x and "a b'c" as a\ b\'c.
#   - Session names starting with $ can be created but NOT targeted by name
#     ("can't find session"); this battery targets sessions by session_id.
#   - list-sessions sorts by NAME (probe: creation zz,aa,"a b'c",$x,mm ->
#     "$x|a b'c|aa|mm|zz"); auto-named new sessions get a numeric name, which
#     sorts before letters but after '$'.
set -euo pipefail

[ $# = 2 ] || { echo "usage: $0 <conf> <nvim-bin>" >&2; exit 64; }
# Validate BEFORE readlink -f: under `set -e` a failing readlink would exit
# silently (no message) for a missing path; the checks below own the error.
[ -f "$1" ] || { echo "conf '$1' not found" >&2; exit 64; }
[ -x "$2" ] || { echo "nvim-bin '$2' is not executable" >&2; exit 64; }
SRC=$(readlink -f "$1")
NVIM=$(readlink -f "$2")

# Resolve explicitly: under `set -e` a failing `command -v` inside a default
# expansion exits silently (04-REVIEW WR-04), same trap as readlink above.
if [ -n "${HYPRMUX_TMUX:-}" ]; then
  TMUXBIN=$HYPRMUX_TMUX
  [ -f "$TMUXBIN" ] && [ -x "$TMUXBIN" ] \
    || { echo "HYPRMUX_TMUX='$TMUXBIN' is not an executable file" >&2; exit 64; }
else
  TMUXBIN=$(command -v tmux) \
    || { echo "no tmux on PATH; set HYPRMUX_TMUX=<real tmux binary>" >&2; exit 64; }
fi
# Refuse wrapper scripts (e.g. tshmux: `exec tmux -f <live conf> "$@"`).
# Empirical (tmux 3.8, 2026-12-21): tmux loads EVERY -f file, so through a
# wrapper the throwaway server also loads the user's live conf and runs its
# plugin loaders; the user's current binds (Vigil M-v/M-V, old slot selects)
# then show up in list-keys and the assertions test the wrong key table.
# Pass the real tmux binary via HYPRMUX_TMUX (the Nix check has pkgs.tmux on
# PATH and is unaffected).
if [ "$(head -c 2 "$TMUXBIN" 2>/dev/null)" = '#!' ]; then
  echo "FAIL: '$TMUXBIN' is a wrapper script; set HYPRMUX_TMUX to the real tmux binary" >&2
  exit 64
fi
TAILBIN=$(command -v tail)
SHBIN=$(command -v sh)
SPATH="$(dirname "$TMUXBIN"):$(dirname "$TAILBIN"):$(dirname "$NVIM")"

L="nav-$$-$(date +%s)"
L0=$L
TD=$(mktemp -d)
export TMUX_TMPDIR=$TD
[ -n "${TERM:-}" ] || export TERM=xterm
mkdir -p "$TD/home" "$TD/cwd" "$TD/cwd2"

# Defensive: strip the plugin loader lines; everything else is the real conf.
CONF=$TD/battery.conf
grep -v '^run-shell' "$SRC" > "$CONF"
WRAP=$TD/wrap.conf
{
  echo "set -g default-shell $SHBIN"
  echo "set -g detach-on-destroy off"
  echo "source-file $CONF"
} > "$WRAP"

CLIENT_PID=""
CLIENT=""
cleanup() {
  # pty client: TERM, bounded wait, then KILL (a `script` client of the
  # second server was once observed to outlive a plain TERM in the trap).
  if [ -n "$CLIENT_PID" ]; then
    kill "$CLIENT_PID" 2>/dev/null || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$CLIENT_PID" 2>/dev/null || break; sleep 0.1; done
    kill -9 "$CLIENT_PID" 2>/dev/null || true
  fi
  env -u TMUX "$TMUXBIN" -L "$L0" kill-server 2>/dev/null || true
  env -u TMUX "$TMUXBIN" -L "${L0}x" kill-server 2>/dev/null || true
  rm -rf "$TD"
}
trap cleanup EXIT

# Empirical (tmux 3.8): a pane's PATH comes from the CREATING client's
# environment - the server-start PATH alone does not reach panes created by
# control clients or by key-press binds (repro: a control-client pane and a
# bind-created pane both carried the client's PATH, not the server's). Every
# client this script spawns therefore carries the pinned environment, so nvim
# panes (S10) resolve to the repo-built nvim and never to the user's, and
# run with the temp HOME/XDG.
PANE_ENV="PATH='$SPATH' HOME='$TD/home' XDG_CONFIG_HOME='$TD/home/.config' XDG_DATA_HOME='$TD/home/.local/share' XDG_STATE_HOME='$TD/home/.local/state' XDG_CACHE_HOME='$TD/home/.cache'"

# Control client. The pinned env leaks into panes created through it (see
# PANE_ENV) and never into the session/global environment (update-environment
# covers neither PATH nor HOME), so S12b's PATH=/nonexistent server keeps its
# documented failure mode. Direct assignments, NOT $PANE_ENV: unquoted variable
# expansion would carry the literal quote characters into the values.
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
    os.environ["XDG_CONFIG_HOME"] = sys.argv[3] + "/.config"
    os.environ["XDG_DATA_HOME"] = sys.argv[3] + "/.local/share"
    os.environ["XDG_STATE_HOME"] = sys.argv[3] + "/.local/state"
    os.environ["XDG_CACHE_HOME"] = sys.argv[3] + "/.cache"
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

# expect <label> <expected> <cmd...>: bounded poll (default ~4s, 0.1s steps)
# until the command's stdout equals expected. A match on a positive assertion
# is also the evidence that the key press was processed.
expect() {
  local label=$1 want=$2 got=""; shift 2
  for _ in $(seq 1 "${EXPECT_N:-40}"); do
    got=$("$@" 2>/dev/null || true)
    [ "$got" = "$want" ] && { ok "$label" "$want"; return 0; }
    sleep 0.1
  done
  fail "$label" "$want" "$got"
}

key() { tmuxc send-keys -K -c "$CLIENT" "$1"; sleep 0.1; }
# current session id / name of the pty client
cur() { tmuxc list-clients -F '#{session_id}' | head -1; }
curname() { tmuxc list-clients -F '#{client_session}' | head -1; }
dp() { tmuxc display -p -t "$(cur)" "$1"; }
arm() { dp "#{?$1,1,0}"; }
nwin() { tmuxc list-windows -t "$(cur)" | wc -l | tr -d ' '; }
npane() { tmuxc list-panes -t "$(cur)" | wc -l | tr -d ' '; }
nsess() { tmuxc list-sessions | wc -l | tr -d ' '; }
clear_arms() {
  for o in window-prev window-next session-prev session-next pane-left pane-right pane-up pane-down; do
    tmuxc set -gqu "@hyprmux-arm-$o"
  done
  sleep 1.2 # let stale expiry cleanups from the previous scenario drain
}

# fresh <name> [windows]: new session with N windows, client switched there by
# session id (never by name: '$x'-style names cannot be targeted by name),
# all other sessions killed (arms are server-global, so they are cleared too).
fresh() {
  local n=$1 w=${2:-1} i s
  SID=$(tmuxc new-session -d -P -F '#{session_id}' -s "$n" -c "$TD/cwd")
  for i in $(seq 2 "$w"); do tmuxc new-window -d -t "$SID:" -c "$TD/cwd"; done
  tmuxc select-window -t "$SID:0"
  tmuxc switch-client -c "$CLIENT" -t "$SID"
  for s in $(tmuxc list-sessions -F '#{session_id}'); do
    [ "$s" = "$SID" ] || tmuxc kill-session -t "$s" 2>/dev/null || true
  done
  clear_arms
}
widx() { dp "#{window_index}"; }
widxs() { tmuxc list-windows -t "$SID" -F "#{window_index}" | tr "\n" " "; }

tmuxc set -g base-index 0 # known baseline for the index assertions

# ---------------------------------------------------------------- S1
echo "== S1 window move non-edge"
fresh s1 3
expect S1-start 0 widx
key M-L; expect S1-next 1 widx
expect S1-arm-clear 0 arm @hyprmux-arm-window-next
key M-H; expect S1-prev 0 widx
expect S1-arm-clear2 0 arm @hyprmux-arm-window-prev

# ---------------------------------------------------------------- S2
echo "== S2 right edge arm + create"
fresh s2 3
tmuxc select-window -t "$(cur):2"
expect S2-at-last 2 widx
key M-L
expect S2-armed 1 arm @hyprmux-arm-window-next
expect S2-index-unchanged 2 widx
expect S2-no-window-yet 3 nwin
msgs=$(tmuxc show-messages -t "$CLIENT" 2>/dev/null | grep -c 'window edge' || true)
info S2-hint "$msgs show-messages lines mention the hint (cosmetic)"
key M-L
expect S2-created 4 nwin
expect S2-new-current 3 widx
expect S2-arm-cleared 0 arm @hyprmux-arm-window-next
cmd=$(dp '#{pane_current_command}')
case "$cmd" in *nvim*) fail S2-terminal shell "$cmd" ;; *) ok S2-terminal "$cmd" ;; esac

# ---------------------------------------------------------------- S3
echo "== S3 left edge arm + create-before"
fresh s3 3
tmuxc select-window -t "$(cur):0"
key M-H
expect S3-armed 1 arm @hyprmux-arm-window-prev
expect S3-no-window-yet 3 nwin
key M-H
expect S3-created 4 nwin
expect S3-new-at-0 0 widx
expect S3-old-shifted "0 1 2 3 " widxs
expect S3-arm-cleared 0 arm @hyprmux-arm-window-prev

# ---------------------------------------------------------------- S4
echo "== S4 landing on last does not arm"
fresh s4 3
tmuxc select-window -t "$SID:1"
key M-L
expect S4-landed 2 widx
expect S4-no-arm 0 arm @hyprmux-arm-window-next

# ---------------------------------------------------------------- S5
echo "== S5 opposite press disarms"
fresh s5 3
tmuxc select-window -t "$SID:2"
key M-L
expect S5-armed 1 arm @hyprmux-arm-window-next
key M-H
expect S5-moved-back 1 widx
expect S5-arm-cleared 0 arm @hyprmux-arm-window-next
key M-L
expect S5-moved-again 2 widx
expect S5-count 3 nwin

# ---------------------------------------------------------------- S6
echo "== S6 session move / edge / create"
fresh a 1
tmuxc new-session -d -s b -c "$TD/cwd"
tmuxc new-session -d -s c -c "$TD/cwd2"
key M-J; expect S6-a-to-b b curname
key M-J; expect S6-b-to-c c curname
key M-J
expect S6-armed 1 arm @hyprmux-arm-session-next
expect S6-no-wrap c curname
expect S6-no-create-yet 3 nsess
key M-J
expect S6-created 4 nsess
newname=$(curname)
case "$newname" in a|b|c) fail S6-client-on-new "a new session" "$newname" ;; *) ok S6-client-on-new "$newname" ;; esac
expect S6-arm-cleared 0 arm @hyprmux-arm-session-next
expect S6-cwd "$TD/cwd2" dp '#{pane_current_path}'
# The new session is auto-named numerically, which sorts BEFORE a/b/c: it is
# the first session by name, so M-K arms there and M-J moves on to a.
clear_arms
key M-K
expect S6-new-is-first-armed 1 arm @hyprmux-arm-session-prev
key M-J; expect S6-next-from-new a curname
expect S6-move-clears-arm 0 arm @hyprmux-arm-session-prev
key M-K; expect S6-prev-back "$newname" curname

# ---------------------------------------------------------------- S7
echo "== S7 session order regression guard (creation order != name order)"
fresh zz 1
tmuxc new-session -d -s aa -c "$TD/cwd"
tmuxc new-session -d -s mm -c "$TD/cwd"
tmuxc switch-client -c "$CLIENT" -t aa
clear_arms
order=$(tmuxc list-sessions -F '#{session_name}' | tr '\n' ' ')
[ "$order" = "aa mm zz " ] && ok S7-list-order "$order" || fail S7-list-order "aa mm zz " "$order"
key M-J; expect S7-aa-to-mm mm curname
key M-J; expect S7-mm-to-zz zz curname
key M-J
expect S7-last-armed 1 arm @hyprmux-arm-session-next
expect S7-last-no-wrap zz curname
key M-K; expect S7-zz-to-mm mm curname
key M-K; expect S7-mm-to-aa aa curname
key M-K
expect S7-first-armed 1 arm @hyprmux-arm-session-prev
expect S7-first-no-wrap aa curname

# ---------------------------------------------------------------- S8
echo "== S8 window arm expiry (D10)"
fresh s8 3
tmuxc select-window -t "$SID:2"
key M-L
expect S8-armed 1 arm @hyprmux-arm-window-next
sleep 1.3
expect S8-expired 0 arm @hyprmux-arm-window-next
key M-L
expect S8-rearmed 1 arm @hyprmux-arm-window-next
expect S8-count-unchanged 3 nwin
key M-L
expect S8-then-creates 4 nwin

echo "== S8b stale expiry must not clear a newer arm (04-REVIEW WR-02)"
# arm (expiry job A due t0+1s) -> disarm by moving away -> move back ->
# re-arm (job B due t1+1s) -> wait past t0+1s, still before t1+1s: job A
# fired and must have cleared nothing (token-guarded expiry); the next press
# creates. Pre-fix, job A cleared the re-arm and this press only re-armed.
now_ms() { echo $(( $(date +%s%N) / 1000000 )); }
fresh s8b 3
tmuxc select-window -t "$SID:2"
t0=$(now_ms); key M-L
expect S8b-armed 1 arm @hyprmux-arm-window-next
key M-H; expect S8b-moved-away 1 widx
expect S8b-disarmed 0 arm @hyprmux-arm-window-next
key M-L; expect S8b-back-on-last 2 widx
t1=$(now_ms); key M-L
expect S8b-rearmed 1 arm @hyprmux-arm-window-next
wait_ms=$(( t0 + 1250 - $(now_ms) ))
[ "$wait_ms" -gt 0 ] && sleep "$(printf '%d.%03d' $((wait_ms / 1000)) $((wait_ms % 1000)))"
if [ $(( $(now_ms) - t1 )) -lt 900 ]; then
  [ "$(arm @hyprmux-arm-window-next)" = 1 ] && ok S8b-survives-stale-expiry 1 \
    || fail S8b-survives-stale-expiry 1 0
  key M-L
  expect S8b-creates 4 nwin
else
  info S8b-timing "re-arm landed $(( $(now_ms) - t1 )) ms ago (>= 900): host too slow to place the probe between the two expiries; not asserted"
fi

# ---------------------------------------------------------------- S9
echo "== S9 editor keys unbound (Alt+v / Alt+V withdrawn, D11)"
# The shipped conf must carry no M-v / M-V binding in ANY key table (a stale
# bind would keep stealing Vigil's keys), and pressing them in a shell pane
# must create neither a pane nor a window. Positive control: the same
# detector must find the M-H nav bind, proving the regex can match.
# Empirical (tmux 3.8): plain `list-keys` is COLUMN-ALIGNED
# (`bind-key  -T root  M-H  if -F ...`) and `#{key}`/`#{table}` are NOT
# list-keys formats (they render empty), so the key is matched by position
# after the optional `-T <table>` / `-n`, on runs of whitespace. Scope: the
# tables the conf binds (root, copy-mode-vi - same as the tmux-listkeys
# check); tmux's built-in emacs copy-mode table has a default `M-v` =
# page-up on every tmux regardless of conf and is not a Vigil collision.
fresh s9 1
keyre='^bind-key[[:space:]]+(-T[[:space:]]+[^[:space:]]+[[:space:]]+)?(-n[[:space:]]+)?M-%s([[:space:]]|$)'
n=$({ tmuxc list-keys -T root; tmuxc list-keys -T copy-mode-vi; } | grep -Ec "$(printf "$keyre" '[vV]')" || true)
[ "$n" = 0 ] && ok S9-listkeys-unbound "$n" || fail S9-listkeys-unbound 0 "$n"
n=$({ tmuxc list-keys -T root; tmuxc list-keys -T copy-mode-vi; } | grep -Ec "$(printf "$keyre" 'H')" || true)
[ "$n" -ge 1 ] && ok S9-detector-control "M-H found ($n)" || fail S9-detector-control ">=1" "$n"
key M-v
expect S9-v-pane-count 1 npane
expect S9-v-window-count 1 nwin
expect S9-v-no-arm 0 arm @hyprmux-arm-pane-left
key M-V
expect S9-V-pane-count 1 npane
expect S9-V-window-count 1 nwin
cmd=$(dp '#{pane_current_command}')
case "$cmd" in *nvim*) fail S9-terminal shell "$cmd" ;; *) ok S9-terminal "$cmd" ;; esac

# ---------------------------------------------------------------- S10
echo "== S10 @pane-is-vim passthrough (D4 hard point)"
# Two vertical windows inside nvim (-O), cursor in the left one, plus a shell
# pane to the right in tmux. Contract: the root bind forwards M-l/M-h to nvim,
# and nvim consumes them (cursor not at its layout edge -> no mux call). tmux
# focus must not move and no pane arm may appear; a broken @pane-is-vim guard
# would move to the shell pane (M-l) or arm pane-left (M-h).
fresh s10 1
: > "$TD/cwd/nvim-a.txt"; : > "$TD/cwd/nvim-b.txt"
tmuxc new-window -t "$SID:" -c "$TD/cwd" "$NVIM" -O "$TD/cwd/nvim-a.txt" "$TD/cwd/nvim-b.txt"
p1=$(dp '#{pane_id}')
EXPECT_N=120 expect S10-pane-is-vim 1 tmuxc display -p -t "$p1" '#{@pane-is-vim}'
tmuxc split-window -h -t "$p1" -c "$TD/cwd"
tmuxc select-pane -t "$p1"
expect S10-focus-p1 "$p1" dp '#{pane_id}'
key M-l
expect S10-vim-move-keeps-focus "$p1" dp '#{pane_id}'
expect S10-vim-move-no-arm 0 arm @hyprmux-arm-pane-right
expect S10-vim-pane-count 2 npane
key M-h
expect S10-vim-move-back-keeps-focus "$p1" dp '#{pane_id}'
expect S10-vim-move-back-no-arm 0 arm @hyprmux-arm-pane-left
# At the tmux left edge with the vim pane current: nvim's smart-splits hands the
# move to the backend (its layout is at the edge), the backend sees tmux's
# edge, and at_edge = "stop" ends the chain - tmux moves nothing, arms nothing.
# A broken guard would arm @hyprmux-arm-pane-left here.
key M-h
expect S10-edge-keeps-focus "$p1" dp '#{pane_id}'
expect S10-edge-no-arm 0 arm @hyprmux-arm-pane-left
expect S10-edge-pane-count 2 npane
# Single-pane window running nvim: a double M-l must not arm and not split -
# the keys go to nvim, whose edge handoff stops at the tmux edge.
tmuxc new-window -t "$SID:" -c "$TD/cwd" "$NVIM"
p2=$(dp '#{pane_id}')
EXPECT_N=120 expect S10-single-pane-is-vim 1 tmuxc display -p -t "$p2" '#{@pane-is-vim}'
key M-l; sleep 0.2; key M-l
expect S10-no-split 1 npane
expect S10-no-arm-single 0 arm @hyprmux-arm-pane-right
# clean up the nvim windows before the next scenario (kill only ours)
tmuxc kill-window -t "$SID:1" 2>/dev/null || true
tmuxc kill-window -t "$SID:2" 2>/dev/null || true

# ---------------------------------------------------------------- S13
echo "== S13 pane edge arm / create / disarm"
pane_case() { # $1 key, $2 arm suffix, $3 flag on the new pane, $4 opposite flag
  local k=$1 a=$2 fa=$3 fo=$4
  fresh "s13$k" 1
  key "M-$k"
  expect "S13-$k-armed" 1 arm "@hyprmux-arm-pane-$a"
  expect "S13-$k-no-split-yet" 1 npane
  key "M-$k"
  expect "S13-$k-created" 2 npane
  expect "S13-$k-new-active-edge" 1 dp "#{$fa}"
  expect "S13-$k-new-not-opposite-edge" 0 dp "#{$fo}"
  expect "S13-$k-arm-cleared" 0 arm "@hyprmux-arm-pane-$a"
  expect "S13-$k-cwd" "$TD/cwd" dp '#{pane_current_path}'
  cmd=$(dp '#{pane_current_command}')
  case "$cmd" in *nvim*) fail "S13-$k-terminal" shell "$cmd" ;; *) ok "S13-$k-terminal" "$cmd" ;; esac
}
pane_case l right pane_at_right pane_at_left
pane_case h left pane_at_left pane_at_right
pane_case j down pane_at_bottom pane_at_top
pane_case k up pane_at_top pane_at_bottom

fresh s13opp 1
key M-l
expect S13-opp-right-armed 1 arm @hyprmux-arm-pane-right
key M-h
expect S13-opp-left-armed 1 arm @hyprmux-arm-pane-left
expect S13-opp-right-cleared 0 arm @hyprmux-arm-pane-right
key M-l
expect S13-opp-right-rearmed 1 arm @hyprmux-arm-pane-right
expect S13-opp-count 1 npane

fresh s13mv 1
key M-l; key M-l
expect S13-mv-two-panes 2 npane
clear_arms
key M-l
expect S13-mv-armed-at-right-edge 1 arm @hyprmux-arm-pane-right
key M-h
expect S13-mv-moved-left 1 dp '#{pane_at_left}'
expect S13-mv-right-cleared 0 arm @hyprmux-arm-pane-right
expect S13-mv-left-cleared 0 arm @hyprmux-arm-pane-left
key M-l
expect S13-mv-moved-right 1 dp '#{pane_at_right}'
expect S13-mv-no-arm 0 arm @hyprmux-arm-pane-right
expect S13-mv-count 2 npane
tmuxc select-pane -L
clear_arms
key M-l
expect S13-notedge-moved 1 dp '#{pane_at_right}'
expect S13-notedge-no-arm 0 arm @hyprmux-arm-pane-right

# ---------------------------------------------------------------- S14
echo "== S14 pane arm expiry + axis independence (D10)"
fresh s14 1
key M-l
expect S14-armed 1 arm @hyprmux-arm-pane-right
sleep 1.3
expect S14-expired 0 arm @hyprmux-arm-pane-right
key M-l
expect S14-rearmed 1 arm @hyprmux-arm-pane-right
expect S14-count-unchanged 1 npane
key M-l
expect S14-then-creates 2 npane

fresh s14b 1
key M-l
expect S14-h-armed 1 arm @hyprmux-arm-pane-right
key M-j
expect S14-v-armed 1 arm @hyprmux-arm-pane-down
expect S14-v-no-split 1 npane
expect S14-h-still-armed 1 arm @hyprmux-arm-pane-right
key M-l
expect S14-h-creates 2 npane

# ---------------------------------------------------------------- S12
echo "== S12 awkward session names + quoting"
fresh '$x' 1
tmuxc new-session -d -s "a b'c" -c "$TD/cwd"
n=$(tmuxc list-sessions -F '#{session_name}' | tr '\n' '|')
[ "$n" = "\$x|a b'c|" ] && ok S12-names "$n" || fail S12-names "\$x|a b'c|" "$n"
clear_arms
key M-J; expect S12-move-from-dollar "a b'c" curname
expect S12-move-no-arm 0 arm @hyprmux-arm-session-next
key M-J
expect S12-edge-armed 1 arm @hyprmux-arm-session-next
expect S12-edge-stays "a b'c" curname
expect S12-edge-no-create 2 nsess
key M-J
expect S12-edge-creates 3 nsess
bad=$(tmuxc show-messages 2>/dev/null | grep -c 'syntax error' || true)
info S12-shell-syntax-errors "$bad (state assertions above are authoritative)"

# ---------------------------------------------------------------- S12c
echo "== S12c hostile cwd on session create (04-REVIEW CR-01 regression)"
# The create branch run-shells `tmux new-session -c <cwd>`; run-shell expands
# the format BEFORE /bin/sh parses it. With the pre-fix "#{pane_current_path}"
# this directory name closed the quote and ran the touch commands (marker
# files appeared). With #{q:...} nothing runs and the new session gets the
# exact cwd. Covers `"`, `;`, `$(...)`, backticks, a space and an apostrophe.
HD="$TD/inj\"; touch $TD/PWNED1; echo \"\$(touch $TD/PWNED2)\`touch $TD/PWNED3\` a'b c;d"
mkdir -p "$HD"
SID=$(tmuxc new-session -d -P -F '#{session_id}' -s inj -c "$HD")
tmuxc switch-client -c "$CLIENT" -t "$SID"
for s in $(tmuxc list-sessions -F '#{session_id}'); do
  [ "$s" = "$SID" ] || tmuxc kill-session -t "$s" 2>/dev/null || true
done
clear_arms
expect S12c-start-cwd "$HD" dp '#{pane_current_path}'
key M-J
expect S12c-armed 1 arm @hyprmux-arm-session-next
key M-J
expect S12c-created 2 nsess
off_inj() { [ "$(curname)" != inj ] && echo 1 || echo 0; }
expect S12c-client-on-new 1 off_inj
expect S12c-cwd-exact "$HD" dp '#{pane_current_path}'
sleep 0.5 # give a (broken) injected command time to run before the negative
pwned=$(ls "$TD" | grep -c '^PWNED' || true)
[ "$pwned" = 0 ] && ok S12c-no-injection "$pwned marker files" || fail S12c-no-injection "0 marker files" "$pwned"

tmuxc kill-server 2>/dev/null || true # restart: the next case needs a fresh PATH
sleep 0.3
kill "$CLIENT_PID" 2>/dev/null || true

echo "== S12b server PATH=/nonexistent (documented assumption, failure mode)"
L="${L0}x"
start_server "$L" /nonexistent
attach_client "$L"
tmuxc new-session -d -s u -c "$TD/cwd"
tmuxc switch-client -c "$CLIENT" -t u
sleep 0.3
key M-J; key M-J; key M-J
sleep 1
expect S12b-no-create 2 nsess
if tmuxc list-sessions >/dev/null 2>&1; then ok S12b-server-alive up; else fail S12b-server-alive up down; fi

[ "$FAILED" = 0 ] || { echo "FAIL: nav-runtime-tmux battery" >&2; exit 1; }
echo "PASS: nav-runtime-tmux battery"
