# Pure renderer: window/session nav actions -> tmux config fragment (string).
# Concatenation (not an indented string) keeps #{ and quoting byte-exact.
{ lib, actions }:
let
  arm = import ./_arm.nix { inherit lib; };
  w = actions.windowNav;
  s = actions.sessionNav;
  clear = o: "set -gqu ${o}";
  # Arm this direction, drop the opposite one, schedule expiry, show the hint.
  armSeq = a: ms: hintMs: lib.concatStringsSep " ; " [
    (clear a.oppArm)
    "set -g ${a.arm} 1"
    "run-shell -b -d ${arm.seconds ms} 'tmux set -gqu ${a.arm} 2>/dev/null'"
    "display-message -d ${toString hintMs} '${a.hint}'"
  ];
  windowBind = d:
    "bind -n ${d.key} if -F '#{${d.edge}}' { if -F '#{${d.arm}}' { ${clear d.arm} ; ${d.create} } { "
    + armSeq d w.armMs w.hintMs
    + " } } { ${d.move} ; ${clear d.arm} ; ${clear d.oppArm} }";
  # run-shell format-expands its argument before /bin/sh sees it, so every
  # server-side value spliced into the shell text goes through #{q:...}
  # (shell-escaped, NOT wrapped in "": that would make the escapes literal).
  # A raw "#{pane_current_path}" let a directory name containing `"`, `$(`,
  # backticks or `;` execute on the create press (04-REVIEW CR-01).
  createSession =
    "run-shell -b 'sid=$(tmux new-session -d -c #{q:pane_current_path} -P -F \"##{session_id}\") && tmux switch-client -c #{q:client_name} -t \"$sid\"'";
  sessionBind = d:
    let
      test = "if-shell 'test \"$(tmux list-sessions -F \"##{session_name}\" | ${d.listEnd})\" ${d.cmp} #{q:session_name}'";
      moveBr = "{ ${d.move} ; ${clear d.arm} ; ${clear d.oppArm} }";
      edgeBr = "{ " + armSeq d s.armMs s.hintMs + " }";
    in
    "bind -n ${d.key} if -F '#{${d.arm}}' { ${clear d.arm} ; ${createSession} } { ${test} "
    + (if d.moveFirst then "${moveBr} ${edgeBr}" else "${edgeBr} ${moveBr}")
    + " }";
in
lib.concatStringsSep "\n" [
  "# Alt-H/L = previous/next window; Alt-J/K = next/previous session (hyprmux)."
  "# A press blocked at an edge arms creation (hint shown); the next press in the"
  "# same direction creates a terminal. A successful move clears the arms."
  (windowBind w.prev)
  (windowBind w.next)
  (sessionBind s.next)
  (sessionBind s.prev)
]
+ "\n"
