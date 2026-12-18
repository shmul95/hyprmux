# Pure renderer: keymap table -> tmux config fragment (string).
# Built with concatStringsSep (not an indented '' string) so output is byte-identical.
{ lib, actions }:
let
  comments = [
    "# Alt-h/j/k/l = pane focus, shared with nvim via smart-splits.nvim."
    "# nvim's smart-splits backend keeps `@pane-is-vim` true while nvim owns the"
    "# pane, so the key is forwarded to nvim, which moves between its own splits and"
    "# falls back to tmux at the edge, and stops at the window edge (kept in step with at_edge = \"stop\" in shmulvim/nix/smart-splits.nix)."
  ];
  dirs = actions.focus.dirs;
  arm = import ./_arm.nix { inherit lib; };
  armMs = actions.focus.armMs;
  hintMs = actions.focus.hintMs;
  clear = o: "set -gqu ${o}";
  root = d:
    "bind -n M-${d.key} if -F '#{@pane-is-vim}' { send-keys M-${d.key} } { if -F '#{${d.tmuxEdge}}' { if -F '#{${d.arm}}' { ${clear d.arm} ; ${d.split} -c '#{pane_current_path}' } { "
    + lib.concatStringsSep " ; " [
      (clear d.oppArm)
      "set -g ${d.arm} 1"
      "run-shell -b -d ${arm.seconds armMs} 'tmux set -gqu ${d.arm} 2>/dev/null'"
      "display-message -d ${toString hintMs} 'pane edge: press M-${d.key} again to create a pane'"
    ]
    + " } } { select-pane -${d.tmuxSel} ; ${clear d.arm} ; ${clear d.oppArm} } }";
  copy = d:
    "bind -T copy-mode-vi M-${d.key} if -F \"#{${d.tmuxEdge}}\" \"\" \"select-pane -${d.tmuxSel}\"";
in
lib.concatStringsSep "\n" (comments ++ map root dirs ++ map copy dirs) + "\n"
