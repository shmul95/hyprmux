# tmux structural renderer checks (03-03). Expected strings are written out
# literally from the plan contract; they are NOT derived from the renderer.
# tmux-structural-render: pure render + standalone conflict gate (TABLE-05) +
# standalone/default derivation identity. The runtime test lives in
# scripts/layer-runtime-tmux.sh and is run by tmux-structural-runtime (or
# manually when the Nix sandbox has no usable pty).
{ self, inputs, config, ... }:
{
  perSystem = { pkgs, lib, system, self', ... }:
    let
      own = config.flake.hyprmux.lib;
      real = config.flake.hyprmux.actions;
      fx = import ../../tests/fixtures/actions-test.nix { };
      fixtures = removeAttrs fx [ "clash" ];

      enabledOwner = { nvim = true; tmux = true; kitty = true; hyprland = false; };
      enabledGuarded = enabledOwner // { hyprland = true; };
      enabledTmuxOff = enabledOwner // { tmux = false; };
      enabledAllOn = { nvim = true; tmux = true; kitty = true; hyprland = true; };

      render = e: a: import ./_structural.nix { inherit lib own; enabled = e; actions = a; };

      gotOwner = render enabledOwner (real // fixtures);
      gotGuarded = render enabledGuarded (real // fixtures);
      gotTmuxOff = render enabledTmuxOff (real // fixtures);
      gotDefault = render own.defaultLayers real;
      gotAllOn = render enabledAllOn real;

      # --- literal expectations (plan 03-03 behavior list; marker fixed) ---
      # Real default table: no action of class `structural` has a tmux binding
      # (the Alt+v / Alt+V editor keys are deferred, 04-CONTEXT D11), so the
      # default render is the empty string - the pre-phase-4 state again.
      wantDefault = "";
      wantOwner = ''
        # hyprmux structural binds (generated)
        bind -n M-F9 run-shell "echo hit >> /tmp/hyprmux-fixture-marker"
      '';
      wantGuarded = ''
        # hyprmux structural binds (generated)
        set -ga update-environment HYPRLAND_INSTANCE_SIGNATURE
        bind -n M-F9 if-shell -b '[ -z "$HYPRLAND_INSTANCE_SIGNATURE" ]' { run-shell "echo hit >> /tmp/hyprmux-fixture-marker" }
      '';

      # --- standalone: TABLE-05 throw on clash, identity on default ---
      stdArgs = {
        inherit inputs lib own;
        pkgs = inputs.nixpkgs.legacyPackages.${system};
      };
      clashThrow = builtins.tryEval
        (toString (import ./_standalone.nix (stdArgs // { actions = fx.clash; })).passthru.conf);
      standaloneDefaultEquals =
        toString (import ./_standalone.nix (stdArgs // { actions = real; })).passthru.conf
        == toString self'.packages.tmux.passthru.conf;

      # Home-Manager-rendered conf (same shape as layers/golden-checks.nix hmConfig):
      # lets the pin battery run against the HM path inside the sandbox (D13).
      hmPinConf = (inputs.home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [
          { programs.hyprmux = { enable = true; }; }
          self.homeManagerModules.default
          { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; }
        ];
      }).config.home.file.".tmux.conf".source;

      w = pkgs.writeText;
    in
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") {
        tmux-structural-render = pkgs.runCommand "tmux-structural-render"
          { nativeBuildInputs = [ pkgs.diffutils ]; } ''
          diff -u ${w "tsr-want-owner" wantOwner} ${w "tsr-got-owner" gotOwner}
          diff -u ${w "tsr-want-guarded" wantGuarded} ${w "tsr-got-guarded" gotGuarded}
          [ ! -s ${w "tsr-got-off" gotTmuxOff} ] || { echo "tmux-off render is not empty" >&2; exit 1; }
          diff -u ${w "tsr-want-default" wantDefault} ${w "tsr-got-default" gotDefault}
          diff -u ${w "tsr-want-default2" wantDefault} ${w "tsr-got-allon" gotAllOn}
          [ "${lib.boolToString clashThrow.success}" = false ] || { echo "standalone did not throw on the clash table" >&2; exit 1; }
          [ "${lib.boolToString standaloneDefaultEquals}" = true ] || { echo "standalone default conf differs from packages.tmux" >&2; exit 1; }
          # positive control: a mutated expectation must make the diff gate fail
          sed 's/M-F9/M-F8/' ${w "tsr-want-owner2" wantOwner} > bad-owner
          if diff -u bad-owner ${w "tsr-got-owner2" gotOwner} >/dev/null; then
            echo "gate did not fail: owner render" >&2; exit 1
          fi
          echo ok > $out
        '';

        # Throwaway `tmux -L` server + pty client; the script toggles
        # HYPRLAND_INSTANCE_SIGNATURE in the session environment (verified to
        # be what if-shell children see) and fires M-F9 via send-keys -K.
        # pty allocation inside the build sandbox was verified with util-linux
        # `script`; if a future nix loses that, run the script manually.
        tmux-structural-runtime = pkgs.runCommand "tmux-structural-runtime"
          {
            nativeBuildInputs = [ pkgs.tmux pkgs.util-linux pkgs.python3 ];
            TERMINFO_DIRS = "${pkgs.ncurses}/share/terminfo";
          } ''
          set -eu
          {
            echo "set -g default-shell ${pkgs.runtimeShell}"
            cat ${w "tsrt-frag-own" gotOwner}
          } > own.conf
          {
            echo "set -g default-shell ${pkgs.runtimeShell}"
            cat ${w "tsrt-frag-guarded" gotGuarded}
          } > guarded.conf
          TERM=xterm bash ${../../scripts/layer-runtime-tmux.sh} "$PWD/own.conf" own
          TERM=xterm bash ${../../scripts/layer-runtime-tmux.sh} "$PWD/guarded.conf" guarded
          echo ok > $out
        '';

        # 04-03: the full nav / arm / create / expiry / passthrough scenario
        # battery in a throwaway `tmux -L` server with a pty client
        # (scripts/nav-runtime-tmux.sh). The RAW conf is passed as-is: the
        # script strips the plugin `run-shell` loader lines itself, so that
        # strip is exercised against the real conf, which contains them.
        # nvim is the repo-built package (temp HOME/XDG inside the script) and
        # its bin dir goes onto the server PATH so the nvim panes of the
        # passthrough scenario (S10) are the repo nvim, never the user's.
        nav-runtime-tmux = pkgs.runCommand "nav-runtime-tmux"
          {
            nativeBuildInputs = [ pkgs.tmux pkgs.util-linux pkgs.python3 ];
            TERMINFO_DIRS = "${pkgs.ncurses}/share/terminfo";
          } ''
          set -eu
          TERM=xterm bash ${../../scripts/nav-runtime-tmux.sh} \
            ${self'.packages.tmux.passthru.conf} ${self'.packages.nvim}/bin/nvim
          echo ok > $out
        '';

        # 05-05: the phase-5 pin / jump / swap battery (scripts/pin-runtime-tmux.sh):
        # pin-runtime-tmux runs it on the standalone conf, pin-runtime-tmux-hm on the
        # Home-Manager-rendered conf. The RAW conf is passed (the script strips the
        # plugin run-shell loader lines itself). No nvim: P9 uses a flagged pane.
        pin-runtime-tmux = pkgs.runCommand "pin-runtime-tmux"
          {
            nativeBuildInputs = [ pkgs.tmux pkgs.util-linux pkgs.python3 ];
            TERMINFO_DIRS = "${pkgs.ncurses}/share/terminfo";
          } ''
          set -eu
          TERM=xterm bash ${../../scripts/pin-runtime-tmux.sh} ${self'.packages.tmux.passthru.conf}
          echo ok > $out
        '';

        pin-runtime-tmux-hm = pkgs.runCommand "pin-runtime-tmux-hm"
          {
            nativeBuildInputs = [ pkgs.tmux pkgs.util-linux pkgs.python3 ];
            TERMINFO_DIRS = "${pkgs.ncurses}/share/terminfo";
          } ''
          set -eu
          TERM=xterm bash ${../../scripts/pin-runtime-tmux.sh} ${hmPinConf}
          echo ok > $out
        '';
      };
    };
}
