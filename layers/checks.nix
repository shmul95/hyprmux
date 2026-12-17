# TABLE-03 gate: every rendered layer fragment must equal its pinned baseline.
#
# Deviation (D-A): whole-file tmux identity is NOT asserted. Phase 1 injects the
# fragment through programs.tshmux.extraConfig, i.e. a second copy of the bind
# block lands after plugin load. Instead we assert (1) fragment == baseline block
# extracted by text markers from the pinned tshmux tmux.conf, and (2) tmux
# list-keys behaviour for M-h/j/k/l is equal with and without the duplicate.
{ inputs, config, ... }:
{
  perSystem = { pkgs, lib, ... }:
    let
      actions = config.flake.hyprmux.actions;
      tmuxFragment = import ./tmux/_render.nix { inherit lib actions; };
      nvimOut = import ./nvim/_render.nix { inherit lib actions; };
      kittyOut = import ./kitty/_render.nix { inherit lib actions; };

      nvimRef = import "${inputs.shmulvim}/nix/smart-splits.nix" { inherit pkgs; };
      pick = c: { sm = c.vim.utility.smart-splits; km = c.vim.keymaps; };
      nvimRefJson = builtins.toJSON (pick nvimRef);
      nvimGotJson = builtins.toJSON (pick nvimOut);
      kittyRefJson = builtins.toJSON (import ../tests/fixtures/kitty.nix);
      kittyGotJson = builtins.toJSON kittyOut;

      w = pkgs.writeText;
      extract = ''
        awk '/^# Alt-h\/j\/k\/l = pane focus/{p=1} p{print} /copy-mode-vi M-l /{exit}' ${inputs.tshmux}/tmux.conf > expected
        test -s expected || { echo "marker extraction empty" >&2; exit 1; }
        test "$(wc -l < expected)" -eq 12 || { echo "expected 12 lines, got $(wc -l < expected)" >&2; exit 1; }
      '';
      mutate = s: builtins.replaceStrings [ "M-h" ] [ "M-x" ] s;
    in
    {
      checks.tmux-byte-identical = pkgs.runCommand "tmux-byte-identical"
        { nativeBuildInputs = [ pkgs.gawk pkgs.diffutils ]; } ''
        ${extract}
        diff -u expected ${w "tmux-fragment" tmuxFragment}
        echo ok > $out
      '';

      checks.nvim-keymaps-identical = pkgs.runCommand "nvim-keymaps-identical"
        { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        diff -u ${w "nvim-ref.json" nvimRefJson} ${w "nvim-got.json" nvimGotJson}
        echo ok > $out
      '';

      checks.kitty-identical = pkgs.runCommand "kitty-identical"
        { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        diff -u ${w "kitty-ref.json" kittyRefJson} ${w "kitty-got.json" kittyGotJson}
        echo ok > $out
      '';

      # The diff gate must FAIL on a wrong key for every layer.
      checks.positive-control = pkgs.runCommand "positive-control"
        { nativeBuildInputs = [ pkgs.gawk pkgs.diffutils ]; } ''
        ${extract}
        ctl() {
          if diff -u "$1" "$2" >/dev/null; then echo "gate did not fail: $3" >&2; exit 1; fi
        }
        ctl expected ${w "tmux-bad" (mutate tmuxFragment)} tmux
        ctl ${w "nvim-ref.json" nvimRefJson} ${w "nvim-bad.json" (builtins.replaceStrings [ "move_cursor_left" ] [ "move_cursor_xxx" ] nvimGotJson)} nvim
        ctl ${w "kitty-ref.json" kittyRefJson} ${w "kitty-bad.json" (builtins.replaceStrings [ "ctrl+shift+c" ] [ "ctrl+shift+x" ] kittyGotJson)} kitty
        echo ok > $out
      '';

      checks.tmux-listkeys-equivalent = pkgs.runCommand "tmux-listkeys-equivalent"
        { nativeBuildInputs = [ pkgs.gawk pkgs.diffutils pkgs.tmux pkgs.gnugrep pkgs.coreutils ]; } ''
        ${extract}
        export HOME=$TMPDIR TMUX_TMPDIR=$TMPDIR
        cp expected confA
        { cat expected; echo; cat ${w "tmux-fragment" tmuxFragment}; } > confB
        run() {
          n=$1; conf=$2
          tmux -L "t$n" -f "$conf" new-session -d -s s 'sleep 60'
          { tmux -L "t$n" list-keys -T root; tmux -L "t$n" list-keys -T copy-mode-vi; } \
            | grep -E ' M-[hjkl] ' | sort > "out$n"
          tmux -L "t$n" kill-server
        }
        run A confA
        run B confB
        test "$(wc -l < outA)" -eq 8 || { echo "expected 8 keys"; cat outA; exit 1; }
        diff -u outA outB
        echo ok > $out
      '';
    };
}
