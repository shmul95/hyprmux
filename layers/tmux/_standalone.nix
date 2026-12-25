# Standalone tmux (tshmux a6f6452 content). Bug-for-bug port: plugin loader and
# stale comment intentionally unchanged; only the focus block is rendered from the keys table.
# Structural binds are appended only when the table produces any (never for the
# real default table), and the whole table must pass assertNoConflicts (TABLE-05).
{ inputs, pkgs, lib, actions, own, enabled ? own.defaultLayers }:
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
          tmuxConf0 = pkgs.replaceVars ./tmux.conf {
            focusBlock = lib.removeSuffix "\n" (import ./_render.nix { inherit lib actions; });
            pinBlock = lib.removeSuffix "\n" (import ./_pin.nix { inherit lib own enabled actions; });
            navBlock = lib.removeSuffix "\n" (import ./_nav.nix { inherit lib actions; });
            pluginPath = allPlugins;
            inherit pluginLoader;
            clipboardCmd = clipboardScript;
            zshBin = "${pkgs.zsh}/bin/zsh";
          };

          # Structural binds appended only when non-empty, so the default value
          # stays the very same derivation (byte-identical output).
          structural = import ./_structural.nix { inherit lib own enabled actions; };
          tmuxConf = if structural == "" then tmuxConf0
            else pkgs.concatText "tmux.conf" [ tmuxConf0 (pkgs.writeText "tmux-structural" ("\n" + structural)) ];

          tshmux = pkgs.writeShellScriptBin "tshmux" ''
            export PATH=${pkgs.lib.makeBinPath [ pkgs.wl-clipboard pkgs.xclip ]}:$PATH
            exec ${pkgs.tmux}/bin/tmux -f ${tmuxConf} "$@"
          '';

          result = tshmux // { passthru = { conf = tmuxConf; inherit allPlugins; }; };
in
# TABLE-05: force the conflict gate before the wrapper can be used.
builtins.seq (own.assertNoConflicts enabled actions) result
