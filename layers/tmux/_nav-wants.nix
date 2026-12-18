# Literal expectations for tmux-nav-render (written out from the plan contract;
# NOT derived from the renderers). Plain strings so quoting stays byte-exact.
let
  createSess = "run-shell -b 'sid=$(tmux new-session -d -c \"#{pane_current_path}\" -P -F \"##{session_id}\") && tmux switch-client -c \"#{client_name}\" -t \"$sid\"'";
in
{
  nav = builtins.concatStringsSep "\n" [
    "# Alt-H/L = previous/next window; Alt-J/K = next/previous session (hyprmux)."
    "# A press blocked at an edge arms creation (hint shown); the next press in the"
    "# same direction creates a terminal. A successful move clears the arms."
    "bind -n M-H if -F '#{window_start_flag}' { if -F '#{@hyprmux-arm-window-prev}' { set -gqu @hyprmux-arm-window-prev ; new-window -b -c '#{pane_current_path}' } { set -gqu @hyprmux-arm-window-next ; set -g @hyprmux-arm-window-prev 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-window-prev 2>/dev/null' ; display-message -d 1500 'window edge: press M-H again to create a window' } } { previous-window ; set -gqu @hyprmux-arm-window-prev ; set -gqu @hyprmux-arm-window-next }"
    "bind -n M-L if -F '#{window_end_flag}' { if -F '#{@hyprmux-arm-window-next}' { set -gqu @hyprmux-arm-window-next ; new-window -a -c '#{pane_current_path}' } { set -gqu @hyprmux-arm-window-prev ; set -g @hyprmux-arm-window-next 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-window-next 2>/dev/null' ; display-message -d 1500 'window edge: press M-L again to create a window' } } { next-window ; set -gqu @hyprmux-arm-window-next ; set -gqu @hyprmux-arm-window-prev }"
    ("bind -n M-J if -F '#{@hyprmux-arm-session-next}' { set -gqu @hyprmux-arm-session-next ; " + createSess + " } { if-shell 'test \"$(tmux list-sessions -F \"##{session_name}\" | tail -1)\" != #{q:session_name}' { switch-client -n ; set -gqu @hyprmux-arm-session-next ; set -gqu @hyprmux-arm-session-prev } { set -gqu @hyprmux-arm-session-prev ; set -g @hyprmux-arm-session-next 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-session-next 2>/dev/null' ; display-message -d 1500 'session edge: press M-J again to create a session' } }")
    ("bind -n M-K if -F '#{@hyprmux-arm-session-prev}' { set -gqu @hyprmux-arm-session-prev ; " + createSess + " } { if-shell 'test \"$(tmux list-sessions -F \"##{session_name}\" | head -1)\" = #{q:session_name}' { set -gqu @hyprmux-arm-session-next ; set -g @hyprmux-arm-session-prev 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-session-prev 2>/dev/null' ; display-message -d 1500 'session edge: press M-K again to create a session' } { switch-client -p ; set -gqu @hyprmux-arm-session-prev ; set -gqu @hyprmux-arm-session-next } }")
  ] + "\n";

  focusRoot = builtins.concatStringsSep "\n" [
    "bind -n M-h if -F '#{@pane-is-vim}' { send-keys M-h } { if -F '#{pane_at_left}' { if -F '#{@hyprmux-arm-pane-left}' { set -gqu @hyprmux-arm-pane-left ; split-window -h -b -c '#{pane_current_path}' } { set -gqu @hyprmux-arm-pane-right ; set -g @hyprmux-arm-pane-left 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-pane-left 2>/dev/null' ; display-message -d 1500 'pane edge: press M-h again to create a pane' } } { select-pane -L ; set -gqu @hyprmux-arm-pane-left ; set -gqu @hyprmux-arm-pane-right } }"
    "bind -n M-j if -F '#{@pane-is-vim}' { send-keys M-j } { if -F '#{pane_at_bottom}' { if -F '#{@hyprmux-arm-pane-down}' { set -gqu @hyprmux-arm-pane-down ; split-window -v -c '#{pane_current_path}' } { set -gqu @hyprmux-arm-pane-up ; set -g @hyprmux-arm-pane-down 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-pane-down 2>/dev/null' ; display-message -d 1500 'pane edge: press M-j again to create a pane' } } { select-pane -D ; set -gqu @hyprmux-arm-pane-down ; set -gqu @hyprmux-arm-pane-up } }"
    "bind -n M-k if -F '#{@pane-is-vim}' { send-keys M-k } { if -F '#{pane_at_top}' { if -F '#{@hyprmux-arm-pane-up}' { set -gqu @hyprmux-arm-pane-up ; split-window -v -b -c '#{pane_current_path}' } { set -gqu @hyprmux-arm-pane-down ; set -g @hyprmux-arm-pane-up 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-pane-up 2>/dev/null' ; display-message -d 1500 'pane edge: press M-k again to create a pane' } } { select-pane -U ; set -gqu @hyprmux-arm-pane-up ; set -gqu @hyprmux-arm-pane-down } }"
    "bind -n M-l if -F '#{@pane-is-vim}' { send-keys M-l } { if -F '#{pane_at_right}' { if -F '#{@hyprmux-arm-pane-right}' { set -gqu @hyprmux-arm-pane-right ; split-window -h -c '#{pane_current_path}' } { set -gqu @hyprmux-arm-pane-left ; set -g @hyprmux-arm-pane-right 1 ; run-shell -b -d 1 'tmux set -gqu @hyprmux-arm-pane-right 2>/dev/null' ; display-message -d 1500 'pane edge: press M-l again to create a pane' } } { select-pane -R ; set -gqu @hyprmux-arm-pane-right ; set -gqu @hyprmux-arm-pane-left } }"
  ] + "\n";

  copyMode = builtins.concatStringsSep "\n" [
    "bind -T copy-mode-vi M-h if -F \"#{pane_at_left}\" \"\" \"select-pane -L\""
    "bind -T copy-mode-vi M-j if -F \"#{pane_at_bottom}\" \"\" \"select-pane -D\""
    "bind -T copy-mode-vi M-k if -F \"#{pane_at_top}\" \"\" \"select-pane -U\""
    "bind -T copy-mode-vi M-l if -F \"#{pane_at_right}\" \"\" \"select-pane -R\""
  ] + "\n";
}
