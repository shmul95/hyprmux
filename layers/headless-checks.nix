# Headless end-to-end checks (03-06, D7 / LAYER-04): nvim + tmux on, kitty and
# hyprland off. headless-eval proves the HM evaluation touches no display
# option and leaves the default tmux/nvim outputs unchanged; headless-tmux-load
# loads the fixture conf in a throwaway `tmux -L` server with an empty
# environment (no DISPLAY / WAYLAND_DISPLAY / HYPRLAND_INSTANCE_SIGNATURE) and
# shows the structural fixture key owned UNGUARDED by tmux; headless-nvim-load
# loads the fixture init headless and shows the TMUX-guarded fallback mapped.
# Fixture actions enter only through the standalone builders and
# internal.extraActions, never through default outputs.
{ self, inputs, config, ... }:
{
  perSystem = { pkgs, lib, system, ... }:
    let
      own = config.flake.hyprmux.lib;
      real = config.flake.hyprmux.actions;
      fx = import ../tests/fixtures/actions-test.nix { };
      fixtures = removeAttrs fx [ "clash" ];

      headless = { nvim = true; tmux = true; kitty = false; hyprland = false; };

      # Raw HM evaluation (mirrors layers/flags-checks.nix) so options like
      # wayland.windowManager.* exist even though nothing sets them. `extra`
      # may be one module or a list of modules.
      hmSrc = inputs.home-manager;
      hmLib = import (hmSrc + "/modules/lib/stdlib-extended.nix") pkgs.lib;
      hmModules = import (hmSrc + "/modules/modules.nix") { inherit pkgs; lib = hmLib; check = true; minimal = false; };
      hm = hyprmux: extra: (hmLib.evalModules {
        modules = [
          self.homeManagerModules.default
          { _module.args.pkgs = hmLib.mkDefault pkgs; }
          { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; }
          { programs.hyprmux = { enable = true; } // hyprmux; }
        ] ++ (if builtins.isList extra then extra else [ extra ])
        ++ hmModules;
        class = "homeManager";
        specialArgs.modulesPath = toString hmSrc + "/modules";
      }).config;

      enabledOf = c: c.programs.hyprmux.internal.enabled;
      ownershipOf = c: c.programs.hyprmux.internal.ownership;
      confPath = c: toString c.home.file.".tmux.conf".source;
      nvimPath = c: toString c.programs.hyprmux.nvim.finalPackage;
      failing = c: map (a: a.message) (lib.filter (a: !a.assertion) c.assertions);

      nvimInstall = { programs.hyprmux.nvim.installPackage = true; };
      kittyOn = { programs.kitty.enable = true; };
      withFx = { programs.hyprmux.internal.extraActions = fixtures; };

      def = hm { } nvimInstall;
      head = hm { layers.kitty.enable = false; layers.hyprland.enable = false; }
        [ nvimInstall kittyOn ];
      headFx = hm { layers.kitty.enable = false; layers.hyprland.enable = false; }
        [ nvimInstall kittyOn withFx ];
      sheet = head.programs.hyprmux.cheatsheet;

      # name -> { got, want } as JSON-comparable values (flags-checks pattern)
      cmp = name: pairs: pkgs.runCommand name { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (k: v: ''
          echo ${lib.escapeShellArg k}
          diff -u ${pkgs.writeText "${k}-want" (builtins.toJSON v.want)} ${pkgs.writeText "${k}-got" (builtins.toJSON v.got)}
        '') pairs)}
        echo ok > $out
      '';
      t = want: got: { inherit want got; };

      evalPairs = {
        enabled = t headless (enabledOf head);
        kitty-untouched = t { kb = { }; clearAll = false; } {
          kb = head.programs.kitty.keybindings;
          clearAll = head.programs.kitty.settings ? clear_all_shortcuts;
        };
        no-display-options = t { hyprland = false; waybar = false; } {
          hyprland = head.wayland.windowManager.hyprland.enable;
          waybar = head.programs.waybar.enable;
        };
        tmux-conf-equals-default = t (confPath def) (confPath head);
        nvim-equals-default = t (nvimPath def) (nvimPath head);
        fixture-owned-by-tmux = t { fixtureCreate = "tmux"; pin = "tmux"; pinJump = "tmux"; swap = "tmux"; } (ownershipOf headFx);
        sheet-has-no-disabled-rows = t { hyprland = false; kitty = false; tmux = true; } {
          hyprland = lib.hasInfix "| hyprland |" sheet;
          kitty = lib.hasInfix "| kitty |" sheet;
          tmux = lib.hasInfix "| tmux |" sheet;
        };
        no-failing-assertions = t [ ] (failing head);
        no-failing-assertions-fx = t [ ] (failing headFx);
      };

      # --- standalone builders with fixture actions, headless layer set ---
      stdTmux = import ./tmux/_standalone.nix {
        inherit inputs lib own;
        pkgs = inputs.nixpkgs.legacyPackages.${system};
        actions = real // fixtures;
        enabled = headless;
      };
      conf = stdTmux.passthru.conf;
      stdNvim = import ./nvim/_standalone.nix {
        inherit inputs lib system own;
        actions = real // fixtures;
        enabled = headless;
      };
      # hyprland-on render of the same table: the positive control's guard text.
      guardedText = import ./tmux/_structural.nix {
        inherit lib own;
        enabled = headless // { hyprland = true; };
        actions = real // fixtures;
      };

      w = pkgs.writeText;
    in
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") {
        headless-eval = cmp "headless-eval" evalPairs;

        # Throwaway `tmux -L` server (tmux-listkeys pattern: run-shell lines
        # stripped into a temp conf) started under `env -i` so the headless
        # host has no DISPLAY / WAYLAND_DISPLAY / HYPRLAND_INSTANCE_SIGNATURE.
        headless-tmux-load = pkgs.runCommand "headless-tmux-load"
          {
            nativeBuildInputs = [ pkgs.tmux ];
            TERMINFO_DIRS = "${pkgs.ncurses}/share/terminfo";
          } ''
          set -eu
          export HOME=$TMPDIR TMUX_TMPDIR=$TMPDIR
          grep -v '^run-shell' ${conf} > $TMPDIR/keys.conf
          T() { env -i HOME="$TMPDIR" TMUX_TMPDIR="$TMPDIR" TERM=xterm TERMINFO_DIRS="$TERMINFO_DIRS" PATH="$PATH" tmux -L hl6 "$@"; }
          T -f $TMPDIR/keys.conf new-session -d -x 80 -y 24 2> $TMPDIR/start.err
          msgs=$(T show-messages 2>&1 || true)
          if { cat $TMPDIR/start.err; printf '%s\n' "$msgs"; } | grep -Eqi 'unknown command|invalid'; then
            echo "tmux reported errors loading the conf:" >&2
            cat $TMPDIR/start.err >&2; printf '%s\n' "$msgs" >&2
            exit 1
          fi
          line=$(T list-keys -T root | grep ' M-F9 ' || true)
          [ -n "$line" ] || { echo "no M-F9 bind in the root table" >&2; exit 1; }
          # tmux owns the structural fixture key: the bind must NOT carry the
          # HYPRLAND_INSTANCE_SIGNATURE runtime guard (LAYER-02).
          if printf '%s\n' "$line" | grep -q 'HYPRLAND_INSTANCE_SIGNATURE'; then
            echo "owner bind unexpectedly guarded: $line" >&2; exit 1
          fi
          # positive control: the same detector must fire on the hyprland-on
          # render of the same table, proving the assertion above can fail.
          if grep ' M-F9 ' ${w "hl-guarded" guardedText} | grep -q 'HYPRLAND_INSTANCE_SIGNATURE'; then :; else
            echo "control did not fail: detector misses a real guard" >&2; exit 1
          fi
          T kill-server 2>/dev/null || true
          echo ok > $out
        '';

        # Headless nvim: the fixture fallback is mapped and TMUX-guarded, no
        # display needed (TMUX unset). maparg is checked in dict form: string
        # form returns "" for Lua-callback keymaps (03-04 finding 2).
        headless-nvim-load = pkgs.runCommand "headless-nvim-load" { } ''
          set -eu
          bin=${stdNvim}/bin/nvim
          export HOME=$TMPDIR XDG_DATA_HOME=$TMPDIR/d XDG_STATE_HOME=$TMPDIR/s XDG_CACHE_HOME=$TMPDIR/c
          # NB: the local result variables are `mapped`/`desc`/`got` — never
          # `out`, which is runCommand's output path.
          mapped=$(env -u TMUX "$bin" --headless "+lua io.write(tostring(vim.fn.maparg('<A-F9>','n',false,true).callback ~= nil))" +q 2> $TMPDIR/err)
          [ "$mapped" = "true" ] || { echo "<A-F9> fixture fallback not mapped: '$mapped'" >&2; cat $TMPDIR/err >&2; exit 1; }
          if grep -Eq 'E[0-9]+:' $TMPDIR/err; then
            echo "nvim stderr has errors:" >&2; cat $TMPDIR/err >&2; exit 1
          fi
          desc=$(env -u TMUX "$bin" --headless "+lua io.write(tostring(vim.fn.maparg('<A-F9>','n',false,true).desc))" +q 2>/dev/null)
          [ "$desc" = "hyprmux fixtureCreate [guarded]" ] || { echo "A-F9 desc '$desc' is not the guarded fallback" >&2; exit 1; }
          # the <A-h> insert map from the existing insert-maps check still resolves
          want="<Esc><Cmd>lua require('smart-splits').move_cursor_left()<CR>"
          got=$(env -u TMUX "$bin" --headless "+lua io.write(vim.fn.maparg('<A-h>','i'))" +q 2>/dev/null)
          [ "$got" = "$want" ] || { echo "insert map <A-h> mismatch: got '$got' want '$want'" >&2; exit 1; }
          echo ok > $out
        '';
      };
    };
}
