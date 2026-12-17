# Pure renderer: keymap table -> nvf-shaped attrset (smart-splits + insert maps).
# backendTmux / extraPlugins are not table data and are excluded.
{ lib, actions }:
let
  dirs = actions.focus.dirs;
  nullKeys = [
    "move_cursor_previous"
    "resize_left" "resize_down" "resize_up" "resize_right"
    "swap_buf_left" "swap_buf_down" "swap_buf_up" "swap_buf_right"
  ];
in
{
  vim.utility.smart-splits = {
    enable = true;
    setupOpts = {
      mux.backend = "smart-splits-backend-tmux";
      move.at_edge = "stop";
    };
    keymaps =
      lib.listToAttrs (map (d: lib.nameValuePair "move_cursor_${d.dir}" d.nvimKey) dirs)
      // lib.genAttrs nullKeys (_: null);
  };

  vim.keymaps = map (d: {
    mode = "i";
    key = d.nvimKey;
    action = "<Esc><Cmd>lua require('smart-splits').move_cursor_${d.dir}()<CR>";
    silent = true;
    desc = "Leave insert mode, then focus ${d.dir} [smart-splits]";
  }) dirs;
}
