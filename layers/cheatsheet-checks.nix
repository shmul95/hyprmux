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

      # Literal expectation: header block + all 18 default rows (8 nvim + 8 tmux + 2 kitty).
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
      '';
    in
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") {
        cheatsheet-render = pkgs.runCommand "cheatsheet-render" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
          # full literal default sheet (header, enabled line, separator, 18 rows, final newline)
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
          echo ok > $out
        '';
      };
    };
}
