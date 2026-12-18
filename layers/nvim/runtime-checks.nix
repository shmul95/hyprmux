# nvim structural renderer checks (03-04). Expected JSON is written out
# literally from the plan contract; it is NOT derived from the renderer.
# nvim-structural-render: pure render + standalone conflict gate (TABLE-05) +
# standalone/default derivation identity. The headless runtime proof
# (nvim-structural-runtime) lives here too.
{ self, inputs, config, ... }:
{
  perSystem = { pkgs, lib, system, self', ... }:
    let
      own = config.flake.hyprmux.lib;
      real = config.flake.hyprmux.actions;
      fx = import ../../tests/fixtures/actions-test.nix { };
      fixtures = removeAttrs fx [ "clash" ];

      # owner: nvim is the only enabled layer with a binding -> unguarded.
      enabledOwner = { nvim = true; tmux = false; kitty = false; hyprland = false; };
      # guarded (A): tmux owns, nvim maps guarded on TMUX only.
      enabledGuarded = { nvim = true; tmux = true; kitty = true; hyprland = false; };
      # guarded by both envs: hyprland on adds HYPRLAND_INSTANCE_SIGNATURE.
      enabledBoth = enabledGuarded // { hyprland = true; };
      enabledOff = enabledGuarded // { nvim = false; };

      render = e: a: builtins.toJSON (import ./_structural.nix { inherit lib own; enabled = e; actions = a; });

      gotOwner = render enabledOwner (real // fixtures);
      gotGuarded = render enabledGuarded (real // fixtures);
      gotBoth = render enabledBoth (real // fixtures);
      gotOff = render enabledOff (real // fixtures);
      gotDefault = render own.defaultLayers real;

      # --- literal expectations (plan contract; JSON keys sorted by toJSON).
      # removeSuffix: an indented '' string keeps its final newline, toJSON
      # does not emit one.
      want = lib.removeSuffix "\n";
      wantOwner = want ''
        {"vim.keymaps":[{"action":"function() vim.cmd([[lua vim.g.fixture_hit = (vim.g.fixture_hit or 0) + 1]]) end","desc":"hyprmux fixtureCreate [own]","key":"<A-F9>","lua":true,"mode":"n","silent":true}]}
      '';
      wantGuarded = want ''
        {"vim.keymaps":[{"action":"function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= \"\" then return end vim.cmd([[lua vim.g.fixture_hit = (vim.g.fixture_hit or 0) + 1]]) end","desc":"hyprmux fixtureCreate [guarded]","key":"<A-F9>","lua":true,"mode":"n","silent":true}]}
      '';
      wantBoth = want ''
        {"vim.keymaps":[{"action":"function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= \"\" or vim.env.HYPRLAND_INSTANCE_SIGNATURE ~= nil and vim.env.HYPRLAND_INSTANCE_SIGNATURE ~= \"\" then return end vim.cmd([[lua vim.g.fixture_hit = (vim.g.fixture_hit or 0) + 1]]) end","desc":"hyprmux fixtureCreate [guarded]","key":"<A-F9>","lua":true,"mode":"n","silent":true}]}
      '';
      wantEmpty = "{}";

      # --- standalone: TABLE-05 throw on clash, identity on default ---
      stdArgs = { inherit inputs lib system own; };
      clashThrow = builtins.tryEval
        (toString (import ./_standalone.nix (stdArgs // { actions = fx.clash; })).outPath);
      standaloneDefaultEquals =
        (import ./_standalone.nix (stdArgs // { actions = real; })).outPath
        == self'.packages.nvim.outPath;

      w = pkgs.writeText;
    in
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") {
        nvim-structural-render = pkgs.runCommand "nvim-structural-render"
          { nativeBuildInputs = [ pkgs.diffutils ]; } ''
          diff -u ${w "nsr-want-owner" wantOwner} ${w "nsr-got-owner" gotOwner}
          diff -u ${w "nsr-want-guarded" wantGuarded} ${w "nsr-got-guarded" gotGuarded}
          diff -u ${w "nsr-want-both" wantBoth} ${w "nsr-got-both" gotBoth}
          [ "${gotOff}" = "${wantEmpty}" ] || { echo "nvim-off render is not empty: ${gotOff}" >&2; exit 1; }
          [ "${gotDefault}" = "${wantEmpty}" ] || { echo "default-table render is not empty: ${gotDefault}" >&2; exit 1; }
          [ "${lib.boolToString clashThrow.success}" = false ] || { echo "standalone did not throw on the clash table" >&2; exit 1; }
          [ "${lib.boolToString standaloneDefaultEquals}" = true ] || { echo "standalone default nvim differs from packages.nvim" >&2; exit 1; }
          # positive control: a mutated expectation must make the diff gate fail
          sed 's/fixtureCreate/fixtureXreate/' ${w "nsr-want-owner2" wantOwner} > bad-owner
          if diff -u bad-owner ${w "nsr-got-owner2" gotOwner} >/dev/null; then
            echo "gate did not fail: owner render" >&2; exit 1
          fi
          echo ok > $out
        '';
      };
    };
}
