# NAV-03: insert-mode Alt+hjkl maps on the migrated nvim build.
{ ... }: {
  perSystem = { pkgs, config, ... }: {
    checks.nvim-insert-maps = pkgs.runCommand "nvim-insert-maps" { } ''
      export HOME=$TMPDIR XDG_DATA_HOME=$TMPDIR/d XDG_STATE_HOME=$TMPDIR/s XDG_CACHE_HOME=$TMPDIR/c
      for p in h:left j:down k:up l:right; do
        k=''${p%%:*}; d=''${p##*:}
        want="<Esc><Cmd>lua require('smart-splits').move_cursor_$d()<CR>"
        got=$(${config.packages.nvim}/bin/nvim --headless "+lua io.write(vim.fn.maparg('<A-$k>','i'))" +q 2>&1)
        if [ "$got" != "$want" ]; then
          echo "insert map <A-$k> mismatch: got '$got' want '$want'" >&2
          exit 1
        fi
      done
      # windowNav insert maps stop at the first/last tab (D5, 04-REVIEW WR-01).
      for k in H L; do
        case $k in
          H) want="<Esc><Cmd>if tabpagenr() > 1 | tabprevious | endif<CR>" ;;
          L) want="<Esc><Cmd>if tabpagenr() < tabpagenr('\$') | tabnext | endif<CR>" ;;
        esac
        got=$(${config.packages.nvim}/bin/nvim --headless "+lua io.write(vim.fn.maparg('<A-$k>','i'))" +q 2>&1)
        if [ "$got" != "$want" ]; then
          echo "windowNav insert map <A-$k> mismatch: got '$got' want '$want'" >&2
          exit 1
        fi
      done
      echo ok > $out
    '';
  };
}
