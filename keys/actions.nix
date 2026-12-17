{ ... }: {
  flake.hyprmux.actions.focus = {
    level = "pane";
    dirs = [
      { key = "h"; dir = "left";  tmuxEdge = "pane_at_left";   tmuxSel = "L"; nvimKey = "<A-h>"; }
      { key = "j"; dir = "down";  tmuxEdge = "pane_at_bottom"; tmuxSel = "D"; nvimKey = "<A-j>"; }
      { key = "k"; dir = "up";    tmuxEdge = "pane_at_top";    tmuxSel = "U"; nvimKey = "<A-k>"; }
      { key = "l"; dir = "right"; tmuxEdge = "pane_at_right";  tmuxSel = "R"; nvimKey = "<A-l>"; }
    ];
  };

  flake.hyprmux.actions.kittyStrip = {
    clearAll = true;
    copy = "ctrl+shift+c";
    paste = "ctrl+shift+v";
  };
}
