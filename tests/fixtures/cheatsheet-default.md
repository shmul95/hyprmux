# hyprmux cheat-sheet

Enabled layers: nvim, tmux, kitty

| Action | Level | Class | Owner | Layer | Context | Key | Mode |
|--------|-------|-------|-------|-------|---------|-----|------|
| editorPane | pane | structural | tmux | nvim | n | <A-v> | guarded |
| editorPane | pane | structural | tmux | nvim | i | <A-v> | guarded |
| editorPane | pane | structural | tmux | tmux | root | M-v | own |
| editorWindow | window | structural | tmux | nvim | n | <A-V> | guarded |
| editorWindow | window | structural | tmux | nvim | i | <A-V> | guarded |
| editorWindow | window | structural | tmux | tmux | root | M-V | own |
| focus | pane | nav | chain | nvim | n | <A-h> | own |
| focus | pane | nav | chain | nvim | i | <A-h> | own |
| focus | pane | nav | chain | nvim | n | <A-j> | own |
| focus | pane | nav | chain | nvim | i | <A-j> | own |
| focus | pane | nav | chain | nvim | n | <A-k> | own |
| focus | pane | nav | chain | nvim | i | <A-k> | own |
| focus | pane | nav | chain | nvim | n | <A-l> | own |
| focus | pane | nav | chain | nvim | i | <A-l> | own |
| focus | pane | nav | chain | tmux | root | M-h | own |
| focus | pane | nav | chain | tmux | copy-mode-vi | M-h | own |
| focus | pane | nav | chain | tmux | root | M-j | own |
| focus | pane | nav | chain | tmux | copy-mode-vi | M-j | own |
| focus | pane | nav | chain | tmux | root | M-k | own |
| focus | pane | nav | chain | tmux | copy-mode-vi | M-k | own |
| focus | pane | nav | chain | tmux | root | M-l | own |
| focus | pane | nav | chain | tmux | copy-mode-vi | M-l | own |
| kittyStrip | - | static | - | kitty | kitty | ctrl+shift+c | own |
| kittyStrip | - | static | - | kitty | kitty | ctrl+shift+v | own |
| sessionNav | session | nav | chain | tmux | root | M-J | own |
| sessionNav | session | nav | chain | tmux | root | M-K | own |
| windowNav | window | nav | chain | nvim | n | <A-H> | own |
| windowNav | window | nav | chain | nvim | i | <A-H> | own |
| windowNav | window | nav | chain | nvim | n | <A-L> | own |
| windowNav | window | nav | chain | nvim | i | <A-L> | own |
| windowNav | window | nav | chain | tmux | root | M-H | own |
| windowNav | window | nav | chain | tmux | root | M-L | own |
