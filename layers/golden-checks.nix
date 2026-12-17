# Fixture-only golden gates (MIG-01/MIG-02/NAV-03). Candidates are built from the
# migrated hyprmux outputs, normalized with tests/fixtures/normalize.pl and diffed
# against the committed fixtures; no old inputs are referenced.
# Candidate expressions mirror scripts/gen-golden.sh (variants.nix); keep the alt
# attrsets below identical to the ones there.
{ self, inputs, config, ... }:
{
  perSystem = { pkgs, config, lib, system, ... }:
    let
      fx = ../tests/fixtures;
      norm = "${fx}/normalize.pl";

      # --- alt values (duplicated from scripts/gen-golden.sh variants.nix) ---
      nvimAlt = {
        lazygit.enable = true;
        harpoon.keymaps = { listMarks = "<leader>m"; markFile = "<leader>a"; clearMarks = "<leader>c"; file1 = "<leader>h"; file2 = "<leader>j"; file3 = "<leader>k"; file4 = "<leader>l"; };
        telescope.enable = false;
        gitsigns.enable = false;
        explorer.keymap = "<leader>x";
        clipboard.provider = "wl-copy";
        leader = ",";
        shiftwidth = 2;
        scrolloff = 8;
        theme = { enableColorterm = true; enableItalic = false; };
        languages.list = [ "nix" "rust" ];
        extraConfig = "-- alt-extra";
      };
      tmuxAlt = {
        enableMouse = false;
        enableViCopyMode = false;
        enableSessionRestore = false;
        sessionRestoreInterval = 15;
        clipboard.enable = false;
        status.position = "bottom";
        status.right = "%H:%M";
        theme.yellow = "#FF0000";
        enableShellIntegration = false;
        extraConfig = "set -g @x 1";
      };

      hmConfig = modules: inputs.home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = modules ++ [
          self.homeManagerModules.default
          { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; }
        ];
      };
      hmNvim = cfg: (hmConfig [{ programs.hyprmux = { enable = true; nvim = { installPackage = true; } // cfg; }; }])
        .config.programs.hyprmux.nvim.finalPackage;
      hmTmuxConf = cfg: (hmConfig [{ programs.hyprmux = { enable = true; tmux = cfg; }; }])
        .config.home.file.".tmux.conf".source;
      stdConf = config.packages.tmux.passthru.conf;

      # --- candidate text derivations ---
      nvimText = name: pkg: pkgs.runCommand "cand-${name}" { nativeBuildInputs = [ pkgs.perl ]; } ''
        ${pkg}/bin/nvf-print-config | perl -p ${norm} > $out
      '';
      tmuxText = name: conf: pkgs.runCommand "cand-${name}" { nativeBuildInputs = [ pkgs.perl ]; } ''
        perl -p ${norm} < ${conf} > $out
      '';
      clipText = name: conf: pkgs.runCommand "cand-${name}" { } ''
        p=$(grep -o '/nix/store/[^ "'"'"']*clipboard-copy' ${conf} | head -1)
        test -n "$p"
        cat "$p" > $out
      '';

      cand = {
        nvim-standalone = nvimText "nvim-standalone" config.packages.nvim;
        nvim-hm = nvimText "nvim-hm" (hmNvim { });
        nvim-hm-alt = nvimText "nvim-hm-alt" (hmNvim nvimAlt);
        tmux-standalone = tmuxText "tmux-standalone" stdConf;
        tmux-hm = tmuxText "tmux-hm" (hmTmuxConf { });
        tmux-hm-alt = tmuxText "tmux-hm-alt" (hmTmuxConf tmuxAlt);
        clip-standalone = clipText "clip-standalone" stdConf;
        clip-hm = clipText "clip-hm" (hmTmuxConf { });
      };

      diffCheck = name: candidate: fixture:
        pkgs.runCommand name { nativeBuildInputs = [ pkgs.diffutils ]; } ''
          diff -u ${fx + "/${fixture}"} ${candidate}
          echo ok > $out
        '';

      # --- pins ---
      i = inputs;
      smartSplits = builtins.readFile ./nvim/_smart-splits.nix;
      backendTmux = builtins.head (builtins.match ".*rev = \"([0-9a-f]{40})\".*" smartSplits);
      revsText = pkgs.writeText "revs-cand.txt" ''
        tmuxPluginSensible=${i.tmuxPluginSensible.rev}
        tmuxPluginContinuum=${i.tmuxPluginContinuum.rev}
        tmuxPluginYank=${i.tmuxPluginYank.rev}
        tmuxPluginResurrect=${i.tmuxPluginResurrect.rev}
        nvf=${i.nvf.rev}
        backendTmux=${backendTmux}
      '';
      luaSha = pkgs.runCommand "lua-sha-cand" { } ''
        cd ${./nvim/lua}
        sha256sum clipboard.lua keymap.lua > $out
      '';

      # --- positive control: each mutated candidate must make its gate fail ---
      mutate = name: src: expr: pkgs.runCommand "mut-${name}" { } ''
        sed ${lib.escapeShellArg expr} ${src} > $out
        if cmp -s ${src} $out; then echo "mutation was a no-op: ${name}" >&2; exit 1; fi
      '';
      ctl = name: mutated: fixture: ''
        if diff -u ${fx + "/${fixture}"} ${mutated} >/dev/null; then echo "gate did not fail: ${name}" >&2; exit 1; fi
      '';
      mNvimS = mutate "nvim-standalone" cand.nvim-standalone "0,/move_cursor_left/s//move_cursor_xxx/";
      mNvimH = mutate "nvim-hm" cand.nvim-hm "0,/move_cursor_left/s//move_cursor_xxx/";
      mTmuxS = mutate "tmux-standalone" cand.tmux-standalone "0,/M-h/s//M-x/";
      mTmuxH = mutate "tmux-hm" cand.tmux-hm "0,/M-h/s//M-x/";
      mClip = mutate "clip-standalone" cand.clip-standalone "0,/wl-copy  $/s//wl-copy /";
      mPins = mutate "pins" revsText "0,/=[0-9a-f]/s//=0/";
      mLua = mutate "lua" luaSha "0,/[0-9a-f]/s//0/";
    in
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") {
      nvim-standalone-golden = diffCheck "nvim-standalone-golden" cand.nvim-standalone "nvim-standalone.lua";
      nvim-hm-golden = diffCheck "nvim-hm-golden" cand.nvim-hm "nvim-hm.lua";
      nvim-hm-alt-golden = diffCheck "nvim-hm-alt-golden" cand.nvim-hm-alt "nvim-hm-alt.lua";
      tmux-standalone-golden = diffCheck "tmux-standalone-golden" cand.tmux-standalone "tmux-standalone.conf";
      tmux-hm-golden = diffCheck "tmux-hm-golden" cand.tmux-hm "tmux-hm.conf";
      tmux-hm-alt-golden = diffCheck "tmux-hm-alt-golden" cand.tmux-hm-alt "tmux-hm-alt.conf";

      clipboard-scripts = pkgs.runCommand "clipboard-scripts" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        diff -u ${fx + "/clipboard-standalone.sh"} ${cand.clip-standalone}
        diff -u ${fx + "/clipboard-hm.sh"} ${cand.clip-hm}
        n=$(grep -c 'wl-copy  $' ${cand.clip-standalone})
        [ "$n" = 1 ] || { echo "trailing-space wl-copy count $n != 1" >&2; exit 1; }
        echo ok > $out
      '';

      pins = pkgs.runCommand "pins" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        diff -u ${fx + "/revs.txt"} ${revsText}
        diff -u ${fx + "/lua.sha256"} ${luaSha}
        echo ok > $out
      '';

      golden-positive-control = pkgs.runCommand "golden-positive-control" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
        ${ctl "nvim-standalone" mNvimS "nvim-standalone.lua"}
        ${ctl "nvim-hm" mNvimH "nvim-hm.lua"}
        ${ctl "tmux-standalone" mTmuxS "tmux-standalone.conf"}
        ${ctl "tmux-hm" mTmuxH "tmux-hm.conf"}
        ${ctl "clipboard-standalone" mClip "clipboard-standalone.sh"}
        ${ctl "pins" mPins "revs.txt"}
        ${ctl "lua-sha" mLua "lua.sha256"}
        echo ok > $out
      '';
      };
    };
}
