# Standalone tmux (tshmux a6f6452 content). Bug-for-bug port: plugin loader and
# stale comment intentionally unchanged; only the focus block is rendered from the keys table.
{ inputs, pkgs, lib, actions }:
let
  pluginSources = {
    inherit (inputs)
      tmuxPluginSensible
      tmuxPluginContinuum
      tmuxPluginYank
      tmuxPluginResurrect;
  };
in
let
          # Build Plugins
          mkPlugin = name: src: pkgs.tmuxPlugins.mkTmuxPlugin {
            pluginName = name;
            version = src.rev or "dev";
            inherit src;
            # tmux-resurrect's repo links its test harness into an un-fetched
            # git submodule, leaving dangling symlinks nix's fixup rejects.
            dontCheckForBrokenSymlinks = true;
          };
          pluginSet = pkgs.lib.mapAttrs (n: v: mkPlugin n v) pluginSources;
          allPlugins = pkgs.symlinkJoin {
            name = "tmux-plugins";
            paths = builtins.attrValues pluginSet;
          };

          # "run-shell" lines for the tmux.conf
          pluginLoader = pkgs.lib.concatMapStringsSep "\n"
            (p: "run-shell ${p}/share/tmux-plugins/${p.pluginName}/${p.pluginName}.tmux")
            (builtins.attrValues pluginSet);

          # clipboard command - detect at runtime for proper system integration
          clipboardScript = pkgs.writeShellScript "clipboard-copy" ''
            if [ -n "$WAYLAND_DISPLAY" ] && command -v wl-copy >/dev/null 2>&1; then
              wl-copy
            elif [ -n "$DISPLAY" ] && command -v xclip >/dev/null 2>&1; then
              xclip -selection clipboard
            elif command -v wl-copy >/dev/null 2>&1; then
              wl-copy  
            elif command -v xclip >/dev/null 2>&1; then
              xclip -selection clipboard
            else
              cat > /dev/null
            fi
          '';

          # tmux.conf as a var in nix (focus block rendered from the keys table)
          tmuxConf = pkgs.replaceVars ./tmux.conf {
            focusBlock = lib.removeSuffix "\n" (import ./_render.nix { inherit lib actions; });
            pluginPath = allPlugins;
            inherit pluginLoader;
            clipboardCmd = clipboardScript;
            zshBin = "${pkgs.zsh}/bin/zsh";
          };

          tshmux = pkgs.writeShellScriptBin "tshmux" ''
            export PATH=${pkgs.lib.makeBinPath [ pkgs.wl-clipboard pkgs.xclip ]}:$PATH
            exec ${pkgs.tmux}/bin/tmux -f ${tmuxConf} "$@"
          '';
in
tshmux // { passthru = { conf = tmuxConf; inherit allPlugins; }; }
