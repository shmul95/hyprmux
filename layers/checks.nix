# Kitty gate: the rendered kitty fragment must equal its pinned baseline fixture.
# The nvim/tmux gates are fixture-only and live in layers/golden-checks.nix and
# layers/tmux/checks.nix; no check reads the old shmulvim/tshmux repos any more.
{ config, ... }:
{
  perSystem = { pkgs, lib, ... }:
    let
      actions = config.flake.hyprmux.actions;
      kittyOut = import ./kitty/_render.nix { inherit lib actions; };

      kittyRefJson = builtins.toJSON (import ../tests/fixtures/kitty.nix);
      kittyGotJson = builtins.toJSON kittyOut;

      w = pkgs.writeText;
    in
    {
      checks.kitty-identical = pkgs.runCommand "kitty-identical"
        { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        diff -u ${w "kitty-ref.json" kittyRefJson} ${w "kitty-got.json" kittyGotJson}
        echo ok > $out
      '';

      # The diff gate must FAIL on a wrong key.
      checks.positive-control = pkgs.runCommand "positive-control"
        { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        if diff -u ${w "kitty-ref.json" kittyRefJson} ${w "kitty-bad.json" (builtins.replaceStrings [ "ctrl+shift+c" ] [ "ctrl+shift+x" ] kittyGotJson)} >/dev/null; then
          echo "gate did not fail: kitty" >&2; exit 1
        fi
        echo ok > $out
      '';
    };
}
