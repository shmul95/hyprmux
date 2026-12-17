{ lib, ... }:
let
  dirs = [
    { key = "h"; dir = "left";  tmuxEdge = "pane_at_left";   tmuxSel = "L"; nvimKey = "<A-h>"; }
    { key = "j"; dir = "down";  tmuxEdge = "pane_at_bottom"; tmuxSel = "D"; nvimKey = "<A-j>"; }
    { key = "k"; dir = "up";    tmuxEdge = "pane_at_top";    tmuxSel = "U"; nvimKey = "<A-k>"; }
    { key = "l"; dir = "right"; tmuxEdge = "pane_at_right";  tmuxSel = "R"; nvimKey = "<A-l>"; }
  ];
  copy = "ctrl+shift+c";
  paste = "ctrl+shift+v";
in
{
  flake.hyprmux.actions.focus = {
    class = "nav";
    level = "pane";
    inherit dirs;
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
