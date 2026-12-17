#!/nix/store/0pyz2yqh3dicxn8sgiqgbvp052rxm42h-bash-5.3p20/bin/bash
if [ -n "$WAYLAND_DISPLAY" ] && command -v wl-copy >/dev/null 2>&1; then
  wl-copy
elif [ -n "$DISPLAY" ] && command -v xclip >/dev/null 2>&1; then
  xclip -selection clipboard
elif command -v wl-copy >/dev/null 2>&1; then
  wl-copy  
elif command -v xclip >/dev/null 2>&1; then
  xclip -selection clipboard
else
  cat > /dev/null
fi

