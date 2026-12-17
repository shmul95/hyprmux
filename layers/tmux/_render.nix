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
  root = d:
    "bind -n M-${d.key} if -F '#{@pane-is-vim}' { send-keys M-${d.key} } { if -F '#{${d.tmuxEdge}}' '' 'select-pane -${d.tmuxSel}' }";
  copy = d:
    "bind -T copy-mode-vi M-${d.key} if -F \"#{${d.tmuxEdge}}\" \"\" \"select-pane -${d.tmuxSel}\"";
in
lib.concatStringsSep "\n" (comments ++ map root dirs ++ map copy dirs) + "\n"
