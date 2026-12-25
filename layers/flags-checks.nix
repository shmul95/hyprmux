# HM-eval checks for the layer flags, no-op identity, ownership flip and
# module assertions (03-02). Expected values are literal; fixtures enter only
# through programs.hyprmux.internal.extraActions (never default outputs).
{ self, inputs, config, ... }:
{
  perSystem = { pkgs, lib, system, ... }:
    let
      fx = import ../tests/fixtures/actions-test.nix { };
      fixtures = removeAttrs fx [ "clash" ];

      # Raw HM evaluation (mirrors home-manager/modules/default.nix rawModule) so
      # failing assertions can be inspected instead of thrown by moduleChecks.
      hmSrc = inputs.home-manager;
      hmLib = import (hmSrc + "/modules/lib/stdlib-extended.nix") pkgs.lib;
      hmModules = import (hmSrc + "/modules/modules.nix") { inherit pkgs; lib = hmLib; check = true; minimal = false; };
      hm = hyprmux: extra: (hmLib.evalModules {
        modules = [
          self.homeManagerModules.default
          { _module.args.pkgs = hmLib.mkDefault pkgs; }
          { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; }
          { programs.hyprmux = { enable = true; } // hyprmux; }
          extra
        ] ++ hmModules;
        class = "homeManager";
        specialArgs.modulesPath = toString hmSrc + "/modules";
      }).config;

      enabledOf = c: c.programs.hyprmux.internal.enabled;
      hasConf = c: c.home.file ? ".tmux.conf" && c.home.file.".tmux.conf".enable;
      nvimOk = c: (builtins.tryEval (toString c.programs.hyprmux.nvim.finalPackage)).success;
      confPath = c: toString c.home.file.".tmux.conf".source;
      nvimPath = c: toString c.programs.hyprmux.nvim.finalPackage;
      failing = c: map (a: a.message) (lib.filter (a: !a.assertion) c.assertions);
      own = c: c.programs.hyprmux.internal.ownership;

      withFx = a: { programs.hyprmux.internal.extraActions = a; };
      kittyOn = { programs.kitty.enable = true; };
      nvimInstall = { programs.hyprmux.nvim.installPackage = true; };

      def = hm { } nvimInstall;
      noTmuxOld = hm { tmux.enable = false; } { };
      noTmuxNew = hm { layers.tmux.enable = false; } nvimInstall;
      noNvimNew = hm { layers.nvim.enable = false; } nvimInstall;
      kDef = hm { } kittyOn;
      kOff = hm { layers.kitty.enable = false; } kittyOn;
      hypr = hm { layers.hyprland.enable = true; } nvimInstall;

      fxDef = hm { } (withFx fixtures);
      fxHypr = hm { layers.hyprland.enable = true; } (withFx fixtures);
      fxNoTmux = hm { layers.tmux.enable = false; } (withFx fixtures);
      fxNoTmuxHypr = hm { layers.tmux.enable = false; layers.hyprland.enable = true; } (withFx fixtures);
      fxNone = hm { layers.tmux.enable = false; layers.nvim.enable = false; } (withFx fixtures);
      clashOn = hm { } (withFx fx.clash);
      clashOff = hm { layers.tmux.enable = false; } (withFx fx.clash);
      realHypr = hm { layers.hyprland.enable = true; } (withFx { });
      optFx = { fixtureOptional = { class = "structural"; level = "window"; optionalOwner = true; bindings.nvim = [ { key = "<A-F7>"; context = "n"; } ]; cmd.nvim = "echo"; }; };
      fxOptNone = hm { layers.tmux.enable = false; layers.nvim.enable = false; } (withFx optFx);

      isConflict = m: lib.hasPrefix "hyprmux: key conflict" m;

      # name -> { got, want } as JSON-comparable values
      cmp = name: pairs: pkgs.runCommand name { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (k: v: ''
          echo ${lib.escapeShellArg k}
          diff -u ${pkgs.writeText "${k}-want" (builtins.toJSON v.want)} ${pkgs.writeText "${k}-got" (builtins.toJSON v.got)}
        '') pairs)}
        echo ok > $out
      '';
      t = want: got: { inherit want got; };

      flagsPairs = {
        default-enabled = t { nvim = true; tmux = true; kitty = true; hyprland = false; } (enabledOf def);
        old-tmux-name = t { tmux = false; conf = false; } { tmux = (enabledOf noTmuxOld).tmux; conf = hasConf noTmuxOld; };
        layers-tmux-off = t { conf = false; nvim = true; } { conf = hasConf noTmuxNew; nvim = nvimOk noTmuxNew; };
        layers-nvim-off = t { nvim = false; tmux = true; } { nvim = nvimOk noNvimNew; tmux = hasConf noNvimNew; };
        kitty-default = t { kb = true; clearAll = true; } {
          kb = kDef.programs.kitty.keybindings ? "ctrl+shift+c";
          clearAll = kDef.programs.kitty.settings ? clear_all_shortcuts;
        };
        kitty-off = t { kb = { }; clearAll = false; } {
          kb = kOff.programs.kitty.keybindings;
          clearAll = kOff.programs.kitty.settings ? clear_all_shortcuts;
        };
        tmux-off-no-pin-rows = t { pin = false; pinJump = false; swap = false; } {
          pin = lib.hasInfix "| pin |" noTmuxNew.programs.hyprmux.cheatsheet;
          pinJump = lib.hasInfix "| pinJump |" noTmuxNew.programs.hyprmux.cheatsheet;
          swap = lib.hasInfix "| swap |" noTmuxNew.programs.hyprmux.cheatsheet;
        };
        tmux-on-has-pin-rows = t true (lib.hasInfix "| pin |" def.programs.hyprmux.cheatsheet);
      };

      noopPairs = {
        tmux-conf-hyprland = t (confPath def) (confPath hypr);
        nvim-hyprland = t (nvimPath def) (nvimPath hypr);
        tmux-conf-real-hyprland = t (confPath def) (confPath realHypr);
        nvim-real-hyprland = t (nvimPath def) (nvimPath realHypr);
        tmux-conf-kitty-off = t (confPath def) (confPath kOff);
        no-failing-default = t [ ] (failing def);
        no-failing-hyprland = t [ ] (failing hypr);
      };

      # Real default table: pin, pinJump, swap are tmux-owned (optionalOwner, 05-01).
      flipPairs = {
        tmux-owner = t { fixtureCreate = "tmux"; pin = "tmux"; pinJump = "tmux"; swap = "tmux"; } (own fxDef);
        hyprland-owner = t { fixtureCreate = "hyprland"; pin = "tmux"; pinJump = "tmux"; swap = "tmux"; } (own fxHypr);
        nvim-owner = t { fixtureCreate = "nvim"; pin = null; pinJump = null; swap = null; } (own fxNoTmux);
        nvim-owner-hyprland-only = t { fixtureCreate = "hyprland"; pin = null; pinJump = null; swap = null; } (own fxNoTmuxHypr);
        none-owner = t { fixtureCreate = null; pin = null; pinJump = null; swap = null; } (own fxNone);
        real-empty = t { pin = "tmux"; pinJump = "tmux"; swap = "tmux"; } (own def);
      };

      assertPairs = {
        unowned-fails = t [ "hyprmux: structural action 'fixtureCreate' has no enabled owning layer" ] (failing fxNone);
        owned-ok = t [ ] (failing fxDef);
        unowned-optional-ok = t [ ] (failing fxOptNone);
        tmux-off-no-failing = t [ ] (failing noTmuxNew);
        clash-fails = t [ "hyprmux: key conflict in layer 'tmux', context 'root', key 'M-F8': actions 'clashA' and 'clashB'" ]
          (failing clashOn);
        clash-tmux-off-no-conflict = t [ ] (lib.filter isConflict (failing clashOff));
      };

      stubPairs = {
        empty-with-fixture = t [ ] (import ./hyprland/_render.nix {
          inherit lib;
          actions = config.flake.hyprmux.actions // fixtures;
          enabled = enabledOf fxHypr;
          own = config.flake.hyprmux.lib;
        }).binds;
        hyprland-option-only = t true (enabledOf fxHypr).hyprland;
      };

      # positive control: a deliberately wrong expectation must make cmp fail
      control = pkgs.runCommand "layers-positive-control" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        if diff ${pkgs.writeText "w" (builtins.toJSON { nvim = false; })} ${pkgs.writeText "g" (builtins.toJSON { nvim = (enabledOf def).nvim; })} >/dev/null; then
          echo "control did not fail" >&2; exit 1
        fi
        echo ok > $out
      '';
    in
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") {
        layers-flags = cmp "layers-flags" flagsPairs;
        layers-noop = cmp "layers-noop" noopPairs;
        layers-ownership-flip = cmp "layers-ownership-flip" flipPairs;
        layers-assertions = cmp "layers-assertions" assertPairs;
        hyprland-stub = cmp "hyprland-stub" stubPairs;
        layers-positive-control = control;
      };
    };
}
