{ lib, ... }:
let
  # Edge-arming constants (D10): arm expiry and hint display time, in ms.
  armMs = 1000;
  hintMs = 1500;
  # capture timeout in ms for pin/swap slot keys (tunable, D1/D7)
  prefixMs = 2000;
  # hint time in ms for "cancelled" (D4)
  cancelMs = 1000;
  slots = map toString (lib.range 0 9);
  # fixed index of the window-unlinked prune hook: set-hook -g
  # 'window-unlinked[77]' is idempotent across config reloads (set-hook -ag
  # would append a duplicate each reload)
  pinHookIndex = 77;
  pinHints = {
    pin = "pin: press slot 0-9";
    pinnedPrefix = "pinned to ";
    emptyPrefix = "pin: slot ";
    emptySuffix = " is empty";
    swap = "swap: press two slots";
    swapSecond = "swap: press second slot";
    swapped = "swapped";
    swapFail = "swap: need two different pinned slots";
    cancelled = "cancelled";
  };
  pcp = "-c '#{pane_current_path}'";
  dirs = [
    { key = "h"; dir = "left";  tmuxEdge = "pane_at_left";   tmuxSel = "L"; nvimKey = "<A-h>";
      arm = "@hyprmux-arm-pane-left";  oppArm = "@hyprmux-arm-pane-right"; split = "split-window -h -b"; }
    { key = "j"; dir = "down";  tmuxEdge = "pane_at_bottom"; tmuxSel = "D"; nvimKey = "<A-j>";
      arm = "@hyprmux-arm-pane-down";  oppArm = "@hyprmux-arm-pane-up";    split = "split-window -v"; }
    { key = "k"; dir = "up";    tmuxEdge = "pane_at_top";    tmuxSel = "U"; nvimKey = "<A-k>";
      arm = "@hyprmux-arm-pane-up";    oppArm = "@hyprmux-arm-pane-down";  split = "split-window -v -b"; }
    { key = "l"; dir = "right"; tmuxEdge = "pane_at_right";  tmuxSel = "R"; nvimKey = "<A-l>";
      arm = "@hyprmux-arm-pane-right"; oppArm = "@hyprmux-arm-pane-left";  split = "split-window -h"; }
  ];
  windowPrev = {
    key = "M-H"; nvimKey = "<A-H>"; edge = "window_start_flag"; move = "previous-window";
    create = "new-window -b ${pcp}";
    arm = "@hyprmux-arm-window-prev"; oppArm = "@hyprmux-arm-window-next";
    hint = "window edge: press M-H again to create a window";
  };
  windowNext = {
    key = "M-L"; nvimKey = "<A-L>"; edge = "window_end_flag"; move = "next-window";
    create = "new-window -a ${pcp}";
    arm = "@hyprmux-arm-window-next"; oppArm = "@hyprmux-arm-window-prev";
    hint = "window edge: press M-L again to create a window";
  };
  sessionNext = {
    key = "M-J"; move = "switch-client -n"; listEnd = "tail -1"; cmp = "!="; moveFirst = true;
    arm = "@hyprmux-arm-session-next"; oppArm = "@hyprmux-arm-session-prev";
    hint = "session edge: press M-J again to create a session";
  };
  sessionPrev = {
    key = "M-K"; move = "switch-client -p"; listEnd = "head -1"; cmp = "="; moveFirst = false;
    arm = "@hyprmux-arm-session-prev"; oppArm = "@hyprmux-arm-session-next";
    hint = "session edge: press M-K again to create a session";
  };
  copy = "ctrl+shift+c";
  paste = "ctrl+shift+v";
in
{
  flake.hyprmux.actions.focus = {
    class = "nav";
    level = "pane";
    inherit dirs armMs hintMs;
    # Derived from dirs (single source, no drift).
    bindings = {
      nvim = lib.concatMap (d: [
        { key = d.nvimKey; context = "n"; }
        { key = d.nvimKey; context = "i"; }
      ]) dirs;
      tmux = lib.concatMap (d: [
        { key = "M-${d.key}"; context = "root"; }
        { key = "M-${d.key}"; context = "copy-mode-vi"; }
      ]) dirs;
    };
  };

  flake.hyprmux.actions.windowNav = {
    class = "nav";
    level = "window";
    inherit armMs hintMs;
    prev = windowPrev;
    next = windowNext;
    bindings = {
      nvim = lib.concatMap (w: [
        { key = w.nvimKey; context = "n"; }
        { key = w.nvimKey; context = "i"; }
      ]) [ windowPrev windowNext ];
      tmux = [
        { key = windowPrev.key; context = "root"; }
        { key = windowNext.key; context = "root"; }
      ];
    };
  };

  flake.hyprmux.actions.sessionNav = {
    class = "nav";
    level = "session";
    inherit armMs hintMs;
    next = sessionNext;
    prev = sessionPrev;
    bindings.tmux = [
      { key = sessionNext.key; context = "root"; }
      { key = sessionPrev.key; context = "root"; }
    ];
  };

  # Alt+v / Alt+V (editor pane / editor window creation) are NOT bound: the
  # user withdrew the keys on 2026-12-20 because they collide with Vigil
  # (04-CONTEXT D11, CREATE-03, deferred to v2). Structural actions now exist
  # (pin, pinJump, swap, 05-01); the nvim structural renderer renders { } for
  # them (no nvim bindings) and the tmux structural renderer skips actions that
  # carry their own renderer attribute.
  flake.hyprmux.actions.kittyStrip = {
    class = "static";
    clearAll = true;
    inherit copy paste;
    bindings.kitty = [
      { key = copy; context = "kitty"; }
      { key = paste; context = "kitty"; }
    ];
  };

  # Pins are server-global tmux user options `@hyprmux-pin-<slot>` holding
  # `#{window_id}` (D2). Structural so Phase 6 can take ownership (tmux binds
  # then become guarded by the existing mechanism); `optionalOwner` because the
  # nvim fallback is v2 (NVIM-01), so an nvim-only config legitimately has no
  # owner. Shared data lives ONLY on `pin` (single source for the renderer).
  flake.hyprmux.actions.pin = {
    class = "structural";
    level = "slot";
    optionalOwner = true;
    renderer = "pin";
    inherit prefixMs cancelMs slots hintMs;
    hookIndex = pinHookIndex;
    hints = pinHints;
    bindings.tmux = [ { key = "M-n"; context = "root"; } ];
  };

  flake.hyprmux.actions.pinJump = {
    class = "structural";
    level = "slot";
    optionalOwner = true;
    renderer = "pin";
    inherit slots;
    bindings.tmux = map (s: { key = "M-${s}"; context = "root"; }) slots;
  };

  flake.hyprmux.actions.swap = {
    class = "structural";
    level = "slot";
    optionalOwner = true;
    renderer = "pin";
    bindings.tmux = [ { key = "M-s"; context = "root"; } ];
  };
}
