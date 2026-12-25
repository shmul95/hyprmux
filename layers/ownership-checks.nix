# Pure checks for the ownership/conflict core (03-01). Expected values are
# written out literally; they are NOT derived from the functions under test.
{ config, ... }:
{
  perSystem = { pkgs, lib, ... }:
    let
      own = config.flake.hyprmux.lib;
      fx = import ../tests/fixtures/actions-test.nix { };
      fixtures = removeAttrs fx [ "clash" ];
      real = config.flake.hyprmux.actions;
      all = real // fixtures;

      w = pkgs.writeText;
      diffCheck = name: want: got: pkgs.runCommand name { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        diff -u ${w "${name}-want.json" (builtins.toJSON want)} ${w "${name}-got.json" (builtins.toJSON got)}
        echo ok > $out
      '';

      base = { nvim = true; tmux = true; kitty = true; hyprland = false; };
      sets = {
        A = base;
        B = base // { hyprland = true; };
        C = { nvim = true; };
        D = { };
      };

      modeStr = e: a: l:
        let m = own.bindMode e a l; g = own.guardEnvs e a l; in
        if m == "guarded" then "guarded[${lib.concatStringsSep "," g}]" else m;
      row = e: a:
        "owner=${toString (own.ownerOf e a)} "
        + lib.concatStringsSep " " (map (l: "${l}=${modeStr e a l}") [ "nvim" "tmux" "hyprland" "kitty" ]);
      matrixGot = lib.listToAttrs (lib.concatMap
        (s: map (an: lib.nameValuePair "${s}.${an}" (row sets.${s} all.${an}))
          [ "fixtureCreate" "fixtureNav" "focus" "kittyStrip" "pin" "pinJump" "swap" ])
        (builtins.attrNames sets));

      matrixWant = {
        "A.fixtureCreate" = "owner=tmux nvim=guarded[TMUX] tmux=own hyprland=none kitty=none";
        "B.fixtureCreate" = "owner=hyprland nvim=guarded[TMUX,HYPRLAND_INSTANCE_SIGNATURE] tmux=guarded[HYPRLAND_INSTANCE_SIGNATURE] hyprland=own kitty=none";
        "C.fixtureCreate" = "owner=nvim nvim=own tmux=none hyprland=none kitty=none";
        "D.fixtureCreate" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "A.fixtureNav" = "owner= nvim=own tmux=own hyprland=none kitty=none";
        "B.fixtureNav" = "owner= nvim=own tmux=own hyprland=none kitty=none";
        "C.fixtureNav" = "owner= nvim=own tmux=none hyprland=none kitty=none";
        "D.fixtureNav" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "A.focus" = "owner= nvim=own tmux=own hyprland=none kitty=none";
        "B.focus" = "owner= nvim=own tmux=own hyprland=none kitty=none";
        "C.focus" = "owner= nvim=own tmux=none hyprland=none kitty=none";
        "D.focus" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "A.kittyStrip" = "owner= nvim=none tmux=none hyprland=none kitty=own";
        "B.kittyStrip" = "owner= nvim=none tmux=none hyprland=none kitty=own";
        "C.kittyStrip" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "D.kittyStrip" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "A.pin" = "owner=tmux nvim=none tmux=own hyprland=none kitty=none";
        "B.pin" = "owner=tmux nvim=none tmux=own hyprland=none kitty=none";
        "C.pin" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "D.pin" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "A.pinJump" = "owner=tmux nvim=none tmux=own hyprland=none kitty=none";
        "B.pinJump" = "owner=tmux nvim=none tmux=own hyprland=none kitty=none";
        "C.pinJump" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "D.pinJump" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "A.swap" = "owner=tmux nvim=none tmux=own hyprland=none kitty=none";
        "B.swap" = "owner=tmux nvim=none tmux=own hyprland=none kitty=none";
        "C.swap" = "owner= nvim=none tmux=none hyprland=none kitty=none";
        "D.swap" = "owner= nvim=none tmux=none hyprland=none kitty=none";
      };

      # default table shape
      act = own.activeBindings own.defaultLayers real;
      count = l: builtins.length (lib.filter (b: b.layer == l) act);
      shapeGot = {
        nvim = count "nvim";
        tmux = count "tmux";
        kitty = count "kitty";
        hyprland = count "hyprland";
        total = builtins.length act;
        conflicts = builtins.length (own.conflicts own.defaultLayers real);
        unowned = own.unowned own.defaultLayers real;
        structural = lib.filter (n: (real.${n}.class or "static") == "structural") (builtins.attrNames real);
      };
      # default table shape: focus (8 nvim + 8 tmux) + windowNav (4 nvim + 2
      # tmux) + sessionNav (2 tmux) + kittyStrip (2 kitty) + pin (1 tmux) +
      # pinJump (10 tmux) + swap (1 tmux); structural actions pin, pinJump, swap
      # (optionalOwner, 05-01).
      shapeWant = {
        nvim = 12; tmux = 24; kitty = 2; hyprland = 0; total = 38;
        conflicts = 0; unowned = [ ]; structural = [ "pin" "pinJump" "swap" ];
      };

      # conflicts
      clash = fx.clash;
      msgs = e: t: map (c: c.message) (own.conflicts e t);
      conflictsGot = {
        clash = msgs base clash;
        tmuxDisabled = msgs (base // { tmux = false; }) clash;
        otherContext = msgs base (clash // { clashB = clash.clashB // { bindings.tmux = [ { key = "M-F8"; context = "copy-mode-vi"; } ]; }; });
        otherLayer = msgs base (clash // { clashB = clash.clashB // { bindings = { nvim = [ { key = "M-F8"; context = "root"; } ]; }; }; });
        defaultWithFixtures = msgs base all;
      };
      conflictsWant = {
        clash = [ "hyprmux: key conflict in layer 'tmux', context 'root', key 'M-F8': actions 'clashA' and 'clashB'" ];
        tmuxDisabled = [ ];
        otherContext = [ ];
        otherLayer = [ ];
        defaultWithFixtures = [ ];
      };

      negative = builtins.tryEval (builtins.deepSeq (own.assertNoConflicts base clash) true);
      clean = builtins.tryEval (builtins.deepSeq (own.assertNoConflicts base real) true);
      passthrough = (own.assertNoConflicts base real) == real;
    in
    {
      checks.ownership-matrix = diffCheck "ownership-matrix" matrixWant matrixGot;
      checks.default-table-shape = diffCheck "default-table-shape" shapeWant shapeGot;
      checks.conflicts-detect = diffCheck "conflicts-detect" conflictsWant conflictsGot;

      checks.conflicts-negative = pkgs.runCommand "conflicts-negative" { } ''
        [ "${lib.boolToString (!negative.success)}" = true ] || { echo "assertNoConflicts did not throw on clash" >&2; exit 1; }
        [ "${lib.boolToString clean.success}" = true ] || { echo "clean table threw" >&2; exit 1; }
        [ "${lib.boolToString passthrough}" = true ] || { echo "clean table not passed through unchanged" >&2; exit 1; }
        echo ok > $out
      '';

      # Gate must be able to fail: a mutated expectation must NOT diff clean.
      checks.ownership-positive-control = pkgs.runCommand "ownership-positive-control"
        { nativeBuildInputs = [ pkgs.diffutils pkgs.gnused ]; } ''
        sed 's/owner=tmux/owner=hyprland/' ${w "m-want.json" (builtins.toJSON matrixWant)} > bad.json
        if diff -u bad.json ${w "m-got.json" (builtins.toJSON matrixGot)} >/dev/null; then
          echo "gate did not fail: ownership-matrix" >&2; exit 1
        fi
        echo ok > $out
      '';
    };
}
