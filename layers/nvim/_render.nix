# Pure renderer: keymap table -> nvf-shaped attrset (smart-splits + insert maps).
# backendTmux / extraPlugins are not table data and are excluded.
{ lib, actions }:
let
  dirs = actions.focus.dirs;
  prev = actions.windowNav.prev;
  next = actions.windowNav.next;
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
      # TOP-LEVEL, not move.at_edge: the pinned smart-splits core rev
      # deep-extends its config table and reads `at_edge` at the top level;
      # a `move.at_edge` key is stored but never read, and the effective value
      # fell back to the default (stop under kitty, WRAP elsewhere). Found by
      # the 04-03 runtime battery (S10): outside a kitty environment the edge
      # press wrapped around the tmux panes instead of stopping.
      at_edge = "stop";
    };
    keymaps =
      lib.listToAttrs (map (d: lib.nameValuePair "move_cursor_${d.dir}" d.nvimKey) dirs)
      // lib.genAttrs nullKeys (_: null);
  };

  vim.keymaps = (map (d: {
    mode = "i";
    key = d.nvimKey;
    action = "<Esc><Cmd>lua require('smart-splits').move_cursor_${d.dir}()<CR>";
    silent = true;
    desc = "Leave insert mode, then focus ${d.dir} [smart-splits]";
  }) dirs) ++ [
    # windowNav chain binds (D5): tab pages, stop at the edge (no wrap, no error),
    # in normal AND insert mode (plain :tabprevious/:tabnext wrap: 04-REVIEW WR-01).
    {
      mode = "n";
      key = prev.nvimKey;
      lua = true;
      silent = true;
      desc = "hyprmux windowNav prev";
      action = "function() if vim.fn.tabpagenr() > 1 then vim.cmd([[tabprevious]]) end end";
    }
    {
      mode = "n";
      key = next.nvimKey;
      lua = true;
      silent = true;
      desc = "hyprmux windowNav next";
      action = "function() if vim.fn.tabpagenr() < vim.fn.tabpagenr('$') then vim.cmd([[tabnext]]) end end";
    }
    {
      mode = "i";
      key = prev.nvimKey;
      action = "<Esc><Cmd>if tabpagenr() > 1 | tabprevious | endif<CR>";
      silent = true;
      desc = "Leave insert mode, then previous tab page";
    }
    {
      mode = "i";
      key = next.nvimKey;
      action = "<Esc><Cmd>if tabpagenr() < tabpagenr('$') | tabnext | endif<CR>";
      silent = true;
      desc = "Leave insert mode, then next tab page";
    }
  ];
}
