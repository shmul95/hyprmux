# tmux checks on the standalone conf: focus block once at the original position,
# and 8 Alt+hjkl binds visible to a live tmux server.
{ config, ... }:
let
  actions = config.flake.hyprmux.actions;
  own = config.flake.hyprmux.lib;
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
      # pin / jump / swap block (05-02)
      pwant = import ./_pin-wants.nix { inherit lib; };
      renderPin = enabled: acts: import ./_pin.nix { inherit lib own enabled; actions = acts; };
      allOn = { nvim = true; tmux = true; kitty = true; hyprland = true; };
      hl = k: [ { key = k; context = "global"; } ];
      gAct = actions // {
        pin = actions.pin // { bindings = actions.pin.bindings // { hyprland = hl "ALT, N"; }; };
        pinJump = actions.pinJump // { bindings = actions.pinJump.bindings // { hyprland = hl "ALT, 0"; }; };
        swap = actions.swap // { bindings = actions.swap.bindings // { hyprland = hl "ALT, S"; }; };
      };
      pinOwn = renderPin own.defaultLayers actions;
      pinGuarded = renderPin allOn gAct;
      pinOff = renderPin (own.defaultLayers // { tmux = false; }) actions;
      pinSlow = renderPin own.defaultLayers (actions // { pin = actions.pin // { prefixMs = 1500; }; });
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

      checks.tmux-pin-render = pkgs.runCommand "tmux-pin-render"
        { nativeBuildInputs = [ pkgs.diffutils pkgs.gnugrep pkgs.gnused pkgs.tmux ]; } ''
        own=${w "pin-own" pinOwn}
        gua=${w "pin-guarded" pinGuarded}
        # 1. literal expected block (own mode)
        diff -u ${w "pin-want-full" pwant.full} $own
        # 2. guarded mode
        grep -Fxq -- ${lib.escapeShellArg pwant.guardedPin} $gua \
          || { echo "guarded M-n line differs" >&2; exit 1; }
        grep -Fxq -- ${lib.escapeShellArg pwant.guardedJump5} $gua \
          || { echo "guarded M-5 line differs" >&2; exit 1; }
        [ "$(grep -c '^set -ga update-environment HYPRLAND_INSTANCE_SIGNATURE$' $gua)" = 1 ] \
          || { echo "update-environment line count" >&2; exit 1; }
        [ "$(grep -c '^bind -T hyprmux-' $gua)" = 33 ] || { echo "guarded table lines != 33" >&2; exit 1; }
        [ "$(grep -c '^bind -T hyprmux-' $own)" = 33 ] || { echo "own table lines != 33" >&2; exit 1; }
        [ "$(grep -c "^bind -n .* if-shell -b '\[ -z" $gua)" = 12 ] \
          || { echo "guarded entry binds != 12" >&2; exit 1; }
        [ "$(grep -c "^bind -n .* if-shell -b '\[ -z" $own || true)" = 0 ] \
          || { echo "own render has guarded binds" >&2; exit 1; }
        # 3. tmux off renders nothing
        [ ! -s ${w "pin-off" pinOff} ] || { echo "tmux off must render empty" >&2; exit 1; }
        # 4. prefixMs override
        slow=${w "pin-slow" pinSlow}
        [ "$(grep -c 'run-shell -b -d 1\.500 ' $slow)" = 2 ] \
          || { echo "prefixMs override not in expiry jobs" >&2; exit 1; }
        [ "$(grep -c "display-message -d 1500 'pin: press slot 0-9'" $slow)" = 1 ] \
          || { echo "prefixMs override not in pin hint" >&2; exit 1; }
        if grep -q 'run-shell -b -d 2 ' $slow; then echo "stale -d 2 remains" >&2; exit 1; fi
        # 5. D16 gate: only ids and #{q:client_name} reach shell text
        unq='run-shell .*[^#]#\{(pane_current_path|client_name|window_name|session_name|pane_title)\}'
        if grep -Eq "$unq" $own; then echo "raw format inside run-shell (use #{q:...})" >&2; exit 1; fi
        sed 's/#{q:client_name}/"#{client_name}"/' $own > unq-ctl
        grep -Eq "$unq" unq-ctl || { echo "gate did not fail: raw-format control" >&2; exit 1; }
        [ "$(grep -c 'run-shell -b -d' $own)" = 2 ] || { echo "shell-string run-shell jobs != 2" >&2; exit 1; }
        # 6. ids only
        [ "$(grep -c "set -gF @hyprmux-pin-[0-9] '#{window_id}'" $own)" = 10 ] \
          || { echo "pin writes are not 10 window_id sets" >&2; exit 1; }
        # 7. positive controls
        sed 's/hyprmux-swap2 3 /hyprmux-swap2 4 /' ${w "pin-want-full2" pwant.full} > bad-pin
        if diff -u bad-pin $own >/dev/null; then echo "gate did not fail: pin diff" >&2; exit 1; fi
        [ "$(grep -c ' Any ' $own)" = 3 ] || { echo "expected 3 Any lines" >&2; exit 1; }
        # control: dropping one Any line must change the count away from 3
        sed '0,/ Any /{/ Any /d}' $own > no-any
        if [ "$(grep -c ' Any ' no-any || true)" = 3 ]; then echo "gate did not fail: Any" >&2; exit 1; fi
        grep -F 'window-unlinked[77]' $own >/dev/null || { echo "hook index missing" >&2; exit 1; }
        sed 's/window-unlinked\[77\]/window-unlinked/' $own > no-idx
        if grep -qF 'window-unlinked[77]' no-idx; then echo "gate did not fail: hook index" >&2; exit 1; fi
        # 8. load into a real tmux server (one parse error drops the whole file)
        export HOME=$TMPDIR TMUX_TMPDIR=$TMPDIR
        for f in $own $gua; do
          tmux -L pr -f $f new-session -d -x 80 -y 24 || { echo "tmux failed to load $f" >&2; exit 1; }
          root=$(tmux -L pr list-keys -T root)
          [ "$(echo "$root" | grep -c ' M-[0-9] ')" = 10 ] || { echo "expected 10 M-digit binds" >&2; tmux -L pr kill-server; exit 1; }
          [ "$(echo "$root" | grep -c ' M-n ')" = 1 ] || { echo "M-n" >&2; tmux -L pr kill-server; exit 1; }
          [ "$(echo "$root" | grep -c ' M-s ')" = 1 ] || { echo "M-s" >&2; tmux -L pr kill-server; exit 1; }
          for t in hyprmux-pin hyprmux-swap hyprmux-swap2; do
            [ "$(tmux -L pr list-keys -T $t | wc -l)" = 11 ] || { echo "table $t != 11 keys" >&2; tmux -L pr kill-server; exit 1; }
          done
          [ "$(tmux -L pr show-hooks -g | grep -c 'window-unlinked\[77\]')" = 1 ] \
            || { echo "hook count" >&2; tmux -L pr kill-server; exit 1; }
          tmux -L pr source-file $f
          [ "$(tmux -L pr show-hooks -g | grep -c 'window-unlinked\[77\]')" = 1 ] \
            || { echo "hook duplicated on reload" >&2; tmux -L pr kill-server; exit 1; }
          tmux -L pr kill-server
        done
        echo ok > $out
      '';

      checks.tmux-focus-once = pkgs.runCommand "tmux-focus-once" { } ''
        n=$(grep -c '^# Alt-h/j/k/l = pane focus' ${conf})
        [ "$n" = 1 ] || { echo "marker count $n != 1" >&2; exit 1; }
        start=$(grep -n '^# Alt-h/j/k/l = pane focus' ${conf} | cut -d: -f1)
        len=$(wc -l < ${block})
        sed -n "$start,$((start + len - 1))p" ${conf} | diff - ${block} \
          || { echo "block differs from renderer output" >&2; exit 1; }
        # order: nav block start < focus block < 'bind -n M-:'
        nb=$(grep -n '^bind -n M-H if -F' ${conf} | cut -d: -f1)
        sp=$(grep -n '^bind -n M-: command-prompt' ${conf} | cut -d: -f1)
        [ "$nb" -lt "$start" ] && [ "$((start + len - 1))" -lt "$sp" ] \
          || { echo "block out of position" >&2; exit 1; }
        n=$(grep -c '^bind -n M-[HJKL] select-window' ${conf} || true)
        [ "$n" = 0 ] || { echo "old slot binds still present" >&2; exit 1; }
        echo ok > $out
      '';

      # Text-level duplicate-bind scan (list-keys cannot show duplicates: a second
      # `bind` of the same key silently replaces the first). The unbound-key
      # fallthrough to root is irrelevant here; moving the remaining template
      # binds into the table is a later cleanup (D15).
      checks.tmux-no-duplicate-binds = pkgs.runCommand "tmux-no-duplicate-binds"
        { nativeBuildInputs = [ pkgs.gawk pkgs.gnugrep pkgs.coreutils ]; } ''
        cat > scan.awk <<'AWK'
        /^bind(-key)?[ \t]/ {
          tbl = "prefix"; i = 2
          while (i <= NF) {
            if ($i == "-n") { tbl = "root"; i++ }
            else if ($i == "-T") { tbl = $(i+1); i += 2 }
            else if ($i == "-N") { i += 2 }
            else if ($i ~ /^-/) { i++ }
            else { print tbl " " $i; break }
          }
        }
        AWK
        dups() { awk -f scan.awk "$1" | sort | uniq -d; }
        for f in ${conf} ${../../tests/fixtures/tmux-hm.conf}; do
          d=$(dups $f)
          [ -z "$d" ] || { echo "duplicate binds in $f: $d" >&2; exit 1; }
        done
        ctl() {
          cp ${conf} ctl.conf; chmod u+w ctl.conf
          printf '%s\n' "$1" >> ctl.conf
          [ -n "$(dups ctl.conf)" ] || { echo "gate did not fail: $1" >&2; exit 1; }
        }
        ctl 'bind -n M-n new-window'
        ctl 'bind -T copy-mode-vi v send -X begin-selection'
        ctl 'bind-key -n M-S choose-tree'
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
        one() {
          c=$(tmux -L t list-keys -T root | grep -c " $1 " || true)
          [ "$c" = 1 ] || { echo "expected exactly one root bind for $1, got $c" >&2; tmux -L t kill-server || true; exit 1; }
        }
        for k in M-n M-s M-S M-q M-0 M-1 M-2 M-3 M-4 M-5 M-6 M-7 M-8 M-9; do one $k; done
        if tmux -L t list-keys -T root | grep ' M-n ' | grep -q new-window; then echo "M-n still new-window" >&2; exit 1; fi
        if tmux -L t list-keys -T root | grep ' M-s ' | grep -q choose-tree; then echo "M-s still choose-tree" >&2; exit 1; fi
        tmux -L t list-keys -T root | grep ' M-S ' | grep -q 'choose-tree -s' || { echo "M-S not choose-tree -s" >&2; exit 1; }
        [ "$(tmux -L t show-hooks -g | grep -c 'window-unlinked\[77\]')" = 1 ] || { echo "prune hook count" >&2; exit 1; }
        [ "$(tmux -L t list-keys -T hyprmux-pin | wc -l)" = 11 ] || { echo "hyprmux-pin != 11 keys" >&2; exit 1; }
        # D16 over the whole real conf (incl. the pin block); [^#] skips tmux-escaped ##{...} that the inner tmux expands
        unq='run-shell .*[^#]#\{(pane_current_path|client_name|window_name|session_name|pane_title)\}'
        if grep -Eq "$unq" ${conf}; then echo "raw format inside run-shell in the real conf" >&2; exit 1; fi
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
