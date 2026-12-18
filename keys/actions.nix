{ lib, ... }:
let
  # Edge-arming constants (D10): arm expiry and hint display time, in ms.
  armMs = 1000;
  hintMs = 1500;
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

  flake.hyprmux.actions.editorPane = {
    class = "structural";
    level = "pane";
    bindings = {
      nvim = [ { key = "<A-v>"; context = "n"; } { key = "<A-v>"; context = "i"; } ];
      tmux = [ { key = "M-v"; context = "root"; } ];
    };
    cmd.nvim = "vnew";
    cmd.tmux = "split-window -h ${pcp} nvim";
  };

  flake.hyprmux.actions.editorWindow = {
    class = "structural";
    level = "window";
    bindings = {
      nvim = [ { key = "<A-V>"; context = "n"; } { key = "<A-V>"; context = "i"; } ];
      tmux = [ { key = "M-V"; context = "root"; } ];
    };
    cmd.nvim = "tabnew";
    cmd.tmux = "new-window -a ${pcp} nvim";
  };

  flake.hyprmux.actions.kittyStrip = {
    class = "static";
    clearAll = true;
    inherit copy paste;
    bindings.kitty = [
      { key = copy; context = "kitty"; }
      { key = paste; context = "kitty"; }
    ];
  };
}
