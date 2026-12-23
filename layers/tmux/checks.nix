# tmux checks on the standalone conf: focus block once at the original position,
# and 8 Alt+hjkl binds visible to a live tmux server.
{ config, ... }:
let
  actions = config.flake.hyprmux.actions;
in
{
  perSystem = { pkgs, lib, self', ... }:
    let
      conf = self'.packages.tmux.passthru.conf;
      block = pkgs.writeText "focus-block" (import ./_render.nix { inherit lib actions; });
      want = import ./_nav-wants.nix;
      arm = import ./_arm.nix { inherit lib; };
      navGot = import ./_nav.nix { inherit lib actions; };
      focusGot = import ./_render.nix { inherit lib actions; };
      # a table copy with armMs 1500: both renderers must emit `-d 1.500`
      slow = actions // {
        windowNav = actions.windowNav // { armMs = 1500; };
        sessionNav = actions.sessionNav // { armMs = 1500; };
        focus = actions.focus // { armMs = 1500; };
      };
      navSlow = import ./_nav.nix { inherit lib; actions = slow; };
      focusSlow = import ./_render.nix { inherit lib; actions = slow; };
      secOk = lib.boolToString (
        arm.seconds 1000 == "1" && arm.seconds 1500 == "1.500"
        && arm.seconds 250 == "0.250" && arm.seconds 2000 == "2"
        && arm.seconds 5 == "0.005");
      w = pkgs.writeText;
    in
    {
      checks.tmux-nav-render = pkgs.runCommand "tmux-nav-render"
        { nativeBuildInputs = [ pkgs.diffutils pkgs.gnugrep ]; } ''
        diff -u ${w "nav-want" want.nav} ${w "nav-got" navGot}
        # focus block = 4 armed root binds + the 4 unchanged copy-mode binds
        diff -u ${w "focus-want-root" want.focusRoot} <(grep '^bind -n' ${w "focus-got" focusGot})
        diff -u ${w "focus-want-copy" want.copyMode} <(grep '^bind -T copy-mode-vi' ${w "focus-got2" focusGot})
        [ "${secOk}" = true ] || { echo "_arm.nix seconds cases failed" >&2; exit 1; }
        [ "$(grep -c -e '-d 1\.500 ' ${w "nav-slow" navSlow})" = 4 ] \
          || { echo "armMs override not reflected in nav (-d 1.500 x4 expected)" >&2; exit 1; }
        [ "$(grep -c -e '-d 1\.500 ' ${w "focus-slow" focusSlow})" = 4 ] \
          || { echo "armMs override not reflected in focus" >&2; exit 1; }
        # CR-01: a run-shell body must never splice a raw (un-q:) cwd / client
        # name into shell text. Positive control: the pre-fix form must match.
        unq='run-shell .*#\{(pane_current_path|client_name)\}'
        if grep -Eq "$unq" ${w "nav-got-unq" navGot}; then
          echo "raw #{pane_current_path}/#{client_name} inside run-shell (use #{q:...})" >&2; exit 1
        fi
        sed 's/#{q:pane_current_path}/"#{pane_current_path}"/' ${w "nav-got-unq2" navGot} > unq-ctl
        grep -Eq "$unq" unq-ctl || { echo "gate did not fail: raw-format control" >&2; exit 1; }
        # positive controls: mutated expectations must fail
        sed 's/window_end_flag/window_start_flag/' ${w "nav-want2" want.nav} > bad-nav
        if diff -u bad-nav ${w "nav-got2" navGot} >/dev/null; then
          echo "gate did not fail: nav" >&2; exit 1
        fi
        sed 's/split-window -v -b/split-window -v/' ${w "focus-want2" want.focusRoot} > bad-focus
        if diff -u bad-focus <(grep '^bind -n' ${w "focus-got3" focusGot}) >/dev/null; then
          echo "gate did not fail: focus" >&2; exit 1
        fi
        echo ok > $out
      '';

      checks.tmux-focus-once = pkgs.runCommand "tmux-focus-once" { } ''
        n=$(grep -c '^# Alt-h/j/k/l = pane focus' ${conf})
        [ "$n" = 1 ] || { echo "marker count $n != 1" >&2; exit 1; }
        start=$(grep -n '^# Alt-h/j/k/l = pane focus' ${conf} | cut -d: -f1)
        len=$(wc -l < ${block})
        sed -n "$start,$((start + len - 1))p" ${conf} | diff - ${block} \
          || { echo "block differs from renderer output" >&2; exit 1; }
        # order: nav block start < focus block < 'bind -n M--'
        nb=$(grep -n '^bind -n M-H if -F' ${conf} | cut -d: -f1)
        sp=$(grep -n '^bind -n M-- split-window' ${conf} | cut -d: -f1)
        [ "$nb" -lt "$start" ] && [ "$((start + len - 1))" -lt "$sp" ] \
          || { echo "block out of position" >&2; exit 1; }
        n=$(grep -c '^bind -n M-[HJKL] select-window' ${conf} || true)
        [ "$n" = 0 ] || { echo "old slot binds still present" >&2; exit 1; }
        echo ok > $out
      '';

      checks.tmux-listkeys = pkgs.runCommand "tmux-listkeys" { nativeBuildInputs = [ pkgs.tmux ]; } ''
        export HOME=$TMPDIR TMUX_TMPDIR=$TMPDIR
        # The real conf run-shells the (dead) plugin loader; strip run-shell lines
        # into a temp copy used only for key listing.
        grep -v '^run-shell' ${conf} > $TMPDIR/keys.conf
        tmux -L t -f $TMPDIR/keys.conf new-session -d -x 80 -y 24
        n=$( { tmux -L t list-keys -T root; tmux -L t list-keys -T copy-mode-vi; } | grep -c ' M-[hjkl] ')
        nu=$(tmux -L t list-keys -T root | grep -c ' M-[HJKL] ' || true)
        nold=$(tmux -L t list-keys -T root | grep -c 'select-window -t [0-3]' || true)
        tmux -L t kill-server || true
        # The M-[hjkl] count is case-sensitive (M-h != M-H): the new M-H/J/K/L nav
        # binds do not affect it and it stays 8.
        [ "$n" = 8 ] || { echo "expected 8 M-[hjkl] binds, got $n" >&2; exit 1; }
        [ "$nu" = 4 ] || { echo "expected 4 M-[HJKL] root binds, got $nu" >&2; exit 1; }
        [ "$nold" = 0 ] || { echo "old select-window slot binds present" >&2; exit 1; }
        echo ok > $out
      '';
    };
}
