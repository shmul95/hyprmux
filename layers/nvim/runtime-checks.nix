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

      gotOwner = render enabledOwner fixtures;
      gotGuarded = render enabledGuarded fixtures;
      gotBoth = render enabledBoth fixtures;
      gotOff = render enabledOff fixtures;
      gotDefault = render own.defaultLayers real;

      # --- literal expectations (plan contract; JSON keys sorted by toJSON).
      # removeSuffix: an indented '' string keeps its final newline, toJSON
      # does not emit one.
      want = lib.removeSuffix "\n";
      wantOwner = want ''
        {"vim":{"keymaps":[{"action":"function() vim.cmd([[lua vim.g.fixture_hit = (vim.g.fixture_hit or 0) + 1]]) end","desc":"hyprmux fixtureCreate [own]","key":"<A-F9>","lua":true,"mode":"n","silent":true}]}}
      '';
      wantGuarded = want ''
        {"vim":{"keymaps":[{"action":"function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= \"\" then return end vim.cmd([[lua vim.g.fixture_hit = (vim.g.fixture_hit or 0) + 1]]) end","desc":"hyprmux fixtureCreate [guarded]","key":"<A-F9>","lua":true,"mode":"n","silent":true}]}}
      '';
      wantBoth = want ''
        {"vim":{"keymaps":[{"action":"function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= \"\" or vim.env.HYPRLAND_INSTANCE_SIGNATURE ~= nil and vim.env.HYPRLAND_INSTANCE_SIGNATURE ~= \"\" then return end vim.cmd([[lua vim.g.fixture_hit = (vim.g.fixture_hit or 0) + 1]]) end","desc":"hyprmux fixtureCreate [guarded]","key":"<A-F9>","lua":true,"mode":"n","silent":true}]}}
      '';
      wantEmpty = "{}";
      # Real default table: no action of class `structural` has an nvim binding
      # (the Alt+v / Alt+V editor keys are deferred, 04-CONTEXT D11), so the
      # structural render is the empty attrset again (default output unaffected).
      wantDefault = wantEmpty;
      # windowNav entries appended by layers/nvim/_render.nix (after the 4 focus insert maps).
      gotNav = builtins.toJSON (lib.drop 4 (import ./_render.nix { inherit lib; actions = real; }).vim.keymaps);
      gotSmart = builtins.toJSON (import ./_render.nix { inherit lib; actions = real; }).vim.utility.smart-splits;
      wantNav = want ''
        [{"action":"function() if vim.fn.tabpagenr() > 1 then vim.cmd([[tabprevious]]) end end","desc":"hyprmux windowNav prev","key":"<A-H>","lua":true,"mode":"n","silent":true},{"action":"function() if vim.fn.tabpagenr() < vim.fn.tabpagenr('$') then vim.cmd([[tabnext]]) end end","desc":"hyprmux windowNav next","key":"<A-L>","lua":true,"mode":"n","silent":true},{"action":"<Esc><Cmd>if tabpagenr() > 1 | tabprevious | endif<CR>","desc":"Leave insert mode, then previous tab page","key":"<A-H>","mode":"i","silent":true},{"action":"<Esc><Cmd>if tabpagenr() < tabpagenr('$') | tabnext | endif<CR>","desc":"Leave insert mode, then next tab page","key":"<A-L>","mode":"i","silent":true}]
      '';
      wantSmart = want ''
        {"enable":true,"keymaps":{"move_cursor_down":"<A-j>","move_cursor_left":"<A-h>","move_cursor_previous":null,"move_cursor_right":"<A-l>","move_cursor_up":"<A-k>","resize_down":null,"resize_left":null,"resize_right":null,"resize_up":null,"swap_buf_down":null,"swap_buf_left":null,"swap_buf_right":null,"swap_buf_up":null},"setupOpts":{"at_edge":"stop","mux":{"backend":"smart-splits-backend-tmux"}}}
      '';

      # --- standalone: TABLE-05 throw on clash, identity on default ---
      stdArgs = { inherit inputs lib system own; };
      clashThrow = builtins.tryEval
        (toString (import ./_standalone.nix (stdArgs // { actions = fx.clash; })).outPath);
      standaloneDefaultEquals =
        (import ./_standalone.nix (stdArgs // { actions = real; })).outPath
        == self'.packages.nvim.outPath;

      # --- runtime (task 2): headless nvim proof of the guard. The
      # fixture-table builds live ONLY inside these checks (no default-output
      # exposure): ownerNvim = nvim only, fallbackNvim = defaultLayers (tmux
      # owns, nvim guarded on TMUX).
      ownerNvim = import ./_standalone.nix (stdArgs // {
        actions = real // fixtures;
        enabled = enabledOwner;
      });
      fallbackNvim = import ./_standalone.nix (stdArgs // {
        actions = real // fixtures;
      });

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
          diff -u ${w "nsr-want-default" wantDefault} ${w "nsr-got-default" gotDefault}
          diff -u ${w "nsr-want-nav" wantNav} ${w "nsr-got-nav" gotNav}
          diff -u ${w "nsr-want-smart" wantSmart} ${w "nsr-got-smart" gotSmart}
          [ "${lib.boolToString clashThrow.success}" = false ] || { echo "standalone did not throw on the clash table" >&2; exit 1; }
          [ "${lib.boolToString standaloneDefaultEquals}" = true ] || { echo "standalone default nvim differs from packages.nvim" >&2; exit 1; }
          # positive control: a mutated expectation must make the diff gate fail
          sed 's/fixtureCreate/fixtureXreate/' ${w "nsr-want-owner2" wantOwner} > bad-owner
          if diff -u bad-owner ${w "nsr-got-owner2" gotOwner} >/dev/null; then
            echo "gate did not fail: owner render" >&2; exit 1
          fi
          echo ok > $out
        '';

        # Headless runtime matrix (LAYER-02/LAYER-03). Each case is its own
        # `nvim --headless` process; the assertion reads the fixture counter
        # from stdout ONLY (stderr is not asserted: the smart-splits tmux
        # backend may call tmux at startup inside the sandbox when TMUX is
        # set). maparg is checked in dict form: string-form maparg returns ""
        # for Lua-callback keymaps, dict form exposes .callback.
        nvim-structural-runtime = pkgs.runCommand "nvim-structural-runtime" { } ''
          set -eu
          ownerBin=${ownerNvim}/bin/nvim
          fallbackBin=${fallbackNvim}/bin/nvim
          lua_check='local d = vim.fn.maparg("<A-F9>", "n", false, true); assert(d ~= nil and d.callback ~= nil, "no map for <A-F9>"); vim.g.fixture_hit = 0; vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<A-F9>", true, false, true), "x", false); io.write(tostring(vim.g.fixture_hit))'
          export HOME=$TMPDIR XDG_DATA_HOME=$TMPDIR/d XDG_STATE_HOME=$TMPDIR/s XDG_CACHE_HOME=$TMPDIR/c
          run() { # label want cmd...
            local label=$1 want=$2 got
            shift 2
            got=$("$@" --headless "+lua $lua_check" +q 2>/dev/null || true)
            if [ "$got" != "$want" ]; then
              echo "FAIL [$label]: expected $want, observed '$got'" >&2
              exit 1
            fi
            echo "ok [$label]: $got"
          }
          run owner/TMUX-unset    1 env -u TMUX "$ownerBin"
          run owner/TMUX-set      1 env TMUX=/x "$ownerBin"
          run fallback/TMUX-unset 1 env -u TMUX "$fallbackBin"
          run fallback/TMUX-set   0 env TMUX=/x,1,0 "$fallbackBin"
          # --- 04-02/04-05: tab-nav matrix + withdrawn-key matrix on the
          # default-table maps.
          fk='vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("%s", true, false, true), "x", false)'
          runlua() { # label want lua-chunk cmd...
            local label=$1 want=$2 chunk=$3 got
            shift 3
            got=$("$@" --headless "+lua $chunk" +qa! 2>/dev/null </dev/null || true)
            if [ "$got" != "$want" ]; then
              echo "FAIL [$label]: expected '$want', observed '$got'" >&2
              exit 1
            fi
            echo "ok [$label]: $got"
          }
          # Alt+v / Alt+V are withdrawn (D11): hyprmux must create NO mapping
          # for them, in normal and insert mode, with and without $TMUX. Both
          # maparg forms are read: string form must be "" and the dict form
          # must be empty (a Lua-callback keymap only shows in the dict).
          unbound='local r = {} for _, k in ipairs({"<A-v>", "<A-V>"}) do for _, m in ipairs({"n", "i"}) do local d = vim.fn.maparg(k, m, false, true) r[#r+1] = vim.fn.maparg(k, m) .. "/" .. tostring(next(d) == nil) end end io.write(table.concat(r, ","))'
          unboundWant='/true,/true,/true,/true'
          runlua "unbound/TMUX-unset" "$unboundWant" "$unbound" env -u TMUX "$fallbackBin"
          runlua "unbound/TMUX-set"   "$unboundWant" "$unbound" env TMUX=/x,1,0 "$fallbackBin"
          nav() { printf '%s; io.write(vim.fn.tabpagenr() .. ":" .. vim.v.errmsg)' "$(printf "$fk" "$1")"; }
          # single tab: both directions stay at tab 1, no error text
          runlua "A-H/edge-first"  "1:" "$(nav '<A-H>')" env -u TMUX "$fallbackBin"
          runlua "A-L/edge-last"   "1:" "$(nav '<A-L>')" env -u TMUX "$fallbackBin"
          # two tabs: forward from 1, back from 2, stop at both ends
          runlua "A-L/1-to-2"      "2:" "$(nav '<A-L>')" env -u TMUX "$fallbackBin" +tabnew +tabfirst
          runlua "A-L/2-stays"     "2:" "$(nav '<A-L>')" env -u TMUX "$fallbackBin" +tabnew
          runlua "A-H/2-to-1"      "1:" "$(nav '<A-H>')" env -u TMUX "$fallbackBin" +tabnew
          runlua "A-H/1-stays"     "1:" "$(nav '<A-H>')" env -u TMUX "$fallbackBin" +tabnew +tabfirst
          # insert maps: rhs guarded so they stop at the first/last tab (D5,
          # 04-REVIEW WR-01: plain :tabprevious/:tabnext wrapped)
          runlua "insert-A-H" "<Esc><Cmd>if tabpagenr() > 1 | tabprevious | endif<CR>" 'io.write(vim.fn.maparg("<A-H>", "i"))' env -u TMUX "$fallbackBin"
          runlua "insert-A-L" "<Esc><Cmd>if tabpagenr() < tabpagenr('\$') | tabnext | endif<CR>" 'io.write(vim.fn.maparg("<A-L>", "i"))' env -u TMUX "$fallbackBin"
          # insert-mode edge matrix: `i` enters insert mode, then the Alt key;
          # same expectations as the normal-mode rows above (no wrap, no error)
          inav() { printf '%s; io.write(vim.fn.tabpagenr() .. ":" .. vim.v.errmsg)' "$(printf "$fk" "i$1")"; }
          runlua "i-A-H/edge-first" "1:" "$(inav '<A-H>')" env -u TMUX "$fallbackBin"
          runlua "i-A-L/edge-last"  "1:" "$(inav '<A-L>')" env -u TMUX "$fallbackBin"
          runlua "i-A-L/1-to-2"     "2:" "$(inav '<A-L>')" env -u TMUX "$fallbackBin" +tabnew +tabfirst
          runlua "i-A-L/2-stays"    "2:" "$(inav '<A-L>')" env -u TMUX "$fallbackBin" +tabnew
          runlua "i-A-H/2-to-1"     "1:" "$(inav '<A-H>')" env -u TMUX "$fallbackBin" +tabnew
          runlua "i-A-H/1-stays"    "1:" "$(inav '<A-H>')" env -u TMUX "$fallbackBin" +tabnew +tabfirst
          # positive control: the same feed path drives an insert map, and the
          # pre-fix unguarded rhs (on a scratch key) DOES wrap 1 -> 2 there, so
          # the 1-stays rows above are not passing vacuously
          ctl='vim.keymap.set("i", "<F5>", "<Esc><Cmd>tabprevious<CR>")'
          runlua "i-ctl-unguarded-wraps" "2:" "$ctl; $(inav '<F5>')" env -u TMUX "$fallbackBin" +tabnew +tabfirst
          echo ok > $out
        '';
      };
    };
}
