# Cheat-sheet checks (03-05, TABLE-04). Expected text is written out literally;
# it is NOT derived from the renderer under test. Fixture actions enter only
# through direct renders of the fixture table, never through default outputs.
{ self, inputs, config, ... }:
{
  perSystem = { pkgs, lib, system, self', ... }:
    let
      own = config.flake.hyprmux.lib;
      real = config.flake.hyprmux.actions;
      fx = import ../tests/fixtures/actions-test.nix { };
      fixtures = removeAttrs fx [ "clash" ];
      all = real // fixtures;

      base = { nvim = true; tmux = true; kitty = true; hyprland = false; };
      hypr = base // { hyprland = true; };
      noNvim = base // { nvim = false; };

      w = pkgs.writeText;
      defSheet = own.cheatsheet base real;
      hyprSheet = own.cheatsheet hypr real;
      fxSheet = own.cheatsheet base all;
      fxHyprSheet = own.cheatsheet hypr all;
      fxNoNvimSheet = own.cheatsheet noNvim all;
      noTmuxSheet = own.cheatsheet (base // { tmux = false; }) real;

      # Literal expectation: header block + all 38 default rows (8 nvim + 8 tmux focus + 4+2 windowNav + 2 sessionNav + 2 kitty + pin 1 + pinJump 10 + swap 1 tmux rows).
      wantDefault = ''
        # hyprmux cheat-sheet

        Enabled layers: nvim, tmux, kitty

        | Action | Level | Class | Owner | Layer | Context | Key | Mode |
        |--------|-------|-------|-------|-------|---------|-----|------|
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
        | pin | slot | structural | tmux | tmux | root | M-n | own |
        | pinJump | slot | structural | tmux | tmux | root | M-0 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-1 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-2 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-3 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-4 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-5 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-6 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-7 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-8 | own |
        | pinJump | slot | structural | tmux | tmux | root | M-9 | own |
        | sessionNav | session | nav | chain | tmux | root | M-J | own |
        | sessionNav | session | nav | chain | tmux | root | M-K | own |
        | swap | slot | structural | tmux | tmux | root | M-s | own |
        | windowNav | window | nav | chain | nvim | n | <A-H> | own |
        | windowNav | window | nav | chain | nvim | i | <A-H> | own |
        | windowNav | window | nav | chain | nvim | n | <A-L> | own |
        | windowNav | window | nav | chain | nvim | i | <A-L> | own |
        | windowNav | window | nav | chain | tmux | root | M-H | own |
        | windowNav | window | nav | chain | tmux | root | M-L | own |
      '';

      # Raw HM evaluation (as in layers/flags-checks.nix) for the option check.
      hmSrc = inputs.home-manager;
      hmLib = import (hmSrc + "/modules/lib/stdlib-extended.nix") pkgs.lib;
      hmModules = import (hmSrc + "/modules/modules.nix") { inherit pkgs; lib = hmLib; check = true; minimal = false; };
      hm = hyprmux: (hmLib.evalModules {
        modules = [
          self.homeManagerModules.default
          { _module.args.pkgs = hmLib.mkDefault pkgs; }
          { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; }
          { programs.hyprmux = { enable = true; } // hyprmux; }
        ] ++ hmModules;
        class = "homeManager";
        specialArgs.modulesPath = toString hmSrc + "/modules";
      }).config;

      optDefault = (hm { }).programs.hyprmux.cheatsheet;
      optNoKitty = (hm { layers.kitty.enable = false; }).programs.hyprmux.cheatsheet;
    in
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") {
        cheatsheet-render = pkgs.runCommand "cheatsheet-render" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
          # full literal default sheet (header, enabled line, separator, 38 rows, final newline)
          diff -u ${w "cheatsheet-default-want.md" wantDefault} ${w "cheatsheet-default-got.md" defSheet}

          # hyprland on, real table: rows identical, only the Enabled line differs
          # (|| true: diff exits 1 on any difference and stdenv builds run with pipefail)
          n=$(diff ${w "def.md" defSheet} ${w "hypr.md" hyprSheet} | grep -c '^[<>]' || true)
          [ "$n" = 2 ] || { echo "hyprland variant changed $n lines, want exactly 1 (the Enabled line)" >&2; exit 1; }
          grep -Fqx "Enabled layers: nvim, tmux, hyprland, kitty" ${w "hypr.md" hyprSheet}

          # fixture flips: hyprland off => tmux owns, nvim guarded, no hyprland row
          grep -Fq '| fixtureCreate | window | structural | tmux | tmux | root | M-F9 | own |' ${w "fx.md" fxSheet}
          grep -Fq '| fixtureCreate | window | structural | tmux | nvim | n | <A-F9> | guarded |' ${w "fx.md" fxSheet}
          if grep -Fq '| fixtureCreate | window | structural | tmux | hyprland |' ${w "fx.md" fxSheet}; then
            echo "fixtureCreate hyprland row present with hyprland disabled" >&2; exit 1
          fi

          # fixture flips: hyprland on => hyprland owns, tmux and nvim guarded
          grep -Fq '| fixtureCreate | window | structural | hyprland | hyprland | global | ALT, F9 | own |' ${w "fxh.md" fxHyprSheet}
          grep -Fq '| fixtureCreate | window | structural | hyprland | tmux | root | M-F9 | guarded |' ${w "fxh.md" fxHyprSheet}
          grep -Fq '| fixtureCreate | window | structural | hyprland | nvim | n | <A-F9> | guarded |' ${w "fxh.md" fxHyprSheet}

          # disabled layer: none of its rows ever appear
          if grep -Fq '| nvim |' ${w "fnn.md" fxNoNvimSheet}; then
            echo "nvim rows present with nvim disabled" >&2; exit 1
          fi

          # no duplicate (layer, context, key): Layer=$6 Context=$7 Key=$8 of the pipe-split row
          dup() { grep '^| ' "$1" | grep -v '^| Action' | grep -v '^|--' | awk -F'|' '{gsub(/ /,""); print $6" "$7" "$8}' | sort | uniq -d; }
          [ -z "$(dup ${w "def.md" defSheet})" ] || { echo "duplicate (layer, context, key) in default sheet" >&2; exit 1; }
          # positive control: a copied M-n row must be detected
          { cat ${w "def.md" defSheet}; echo '| pin | slot | structural | tmux | tmux | root | M-n | own |'; } > dupmut.md
          [ -n "$(dup dupmut.md)" ] || { echo "duplicate gate did not fire" >&2; exit 1; }

          # tmux off: no pin rows
          for a in pin pinJump swap; do
            if grep -Fq "| $a |" ${w "nt.md" noTmuxSheet}; then
              echo "$a row present with tmux disabled" >&2; exit 1
            fi
          done
          echo ok > $out
        '';

        # committed golden: the package must equal the fixture byte-for-byte
        cheatsheet-golden = pkgs.runCommand "cheatsheet-golden" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
          diff -u ${../tests/fixtures/cheatsheet-default.md} ${self'.packages.cheatsheet}
          echo ok > $out
        '';

        # owner flip with fixture actions (exact rows, grep -F per plan)
        cheatsheet-owner-flip = pkgs.runCommand "cheatsheet-owner-flip" { } ''
          grep -Fq '| fixtureCreate | window | structural | tmux | tmux | root | M-F9 | own |' ${w "fx.md" fxSheet}
          grep -Fq '| fixtureCreate | window | structural | hyprland | hyprland | global | ALT, F9 | own |' ${w "fxh.md" fxHyprSheet}
          grep -Fq '| fixtureCreate | window | structural | hyprland | tmux | root | M-F9 | guarded |' ${w "fxh.md" fxHyprSheet}
          if grep -Fq '| nvim |' ${w "fnn.md" fxNoNvimSheet}; then
            echo "nvim rows present with nvim disabled" >&2; exit 1
          fi
          echo ok > $out
        '';

        # read-only HM option: equals the package text by default, no kitty rows when kitty off
        cheatsheet-option = pkgs.runCommand "cheatsheet-option" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
          diff -u ${self'.packages.cheatsheet} ${w "hm-cheatsheet-default.md" optDefault}
          if grep -Fq '| kitty |' ${w "hm-cheatsheet-no-kitty.md" optNoKitty}; then
            echo "kitty rows present with layers.kitty.enable = false" >&2; exit 1
          fi
          echo ok > $out
        '';

        # positive control: a mutated fixture must make the golden diff fail
        cheatsheet-positive-control = pkgs.runCommand "cheatsheet-positive-control"
          { nativeBuildInputs = [ pkgs.diffutils pkgs.gnused ]; } ''
          sed 's/<A-h> | own |/<A-x> | own |/' ${../tests/fixtures/cheatsheet-default.md} > mut.md
          if cmp -s ${../tests/fixtures/cheatsheet-default.md} mut.md; then
            echo "mutation was a no-op: cheatsheet-golden" >&2; exit 1
          fi
          if diff -u mut.md ${self'.packages.cheatsheet} >/dev/null; then
            echo "gate did not fail: cheatsheet-golden" >&2; exit 1
          fi
          echo ok > $out
        '';
      };
    };
}
