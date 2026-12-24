# HM tmux.conf + packages builder (port of the tshmux home-manager module).
# Kept in the old IFD form (readFile of the replaceVars derivation) so the final
# writeText store path equals the old module's.
# `actions` feeds the focus renderer (flake table, byte-identical focus block);
# `structuralActions` feeds the structural renderer (HM internal table with
# extraActions merged in) so fixture actions render in tests only.
{ lib, pkgs, inputs, cfg, actions, structuralActions ? actions, own, enabled ? own.defaultLayers, extra }:
let
  inherit (lib) concatStringsSep optionalString optional;

  structural = import ./_structural.nix { inherit lib own enabled; actions = structuralActions; };

  pluginSources = {
    inherit (inputs)
      tmuxPluginSensible
      tmuxPluginContinuum
      tmuxPluginYank
      tmuxPluginResurrect;
  };

  mkPlugin = name: src: pkgs.tmuxPlugins.mkTmuxPlugin {
    pluginName = name;
    version = src.rev or "dev";
    inherit src;
    dontCheckForBrokenSymlinks = true;
  };

  pluginSet = pkgs.lib.mapAttrs mkPlugin pluginSources;
  allPlugins = pkgs.symlinkJoin {
    name = "tmux-plugins";
    paths = builtins.attrValues pluginSet;
  };

  pluginEntryFile = {
    tmuxPluginSensible = "sensible.tmux";
    tmuxPluginContinuum = "continuum.tmux";
    tmuxPluginYank = "yank.tmux";
    tmuxPluginResurrect = "resurrect.tmux";
  };

  pluginLoader = pkgs.lib.concatMapStringsSep "\n"
    (name: "run-shell ${pluginSet.${name}}/share/tmux-plugins/${name}/${pluginEntryFile.${name}}")
    (builtins.attrNames pluginSet);

  continuumSaveInterp = "#(${pluginSet.tmuxPluginContinuum}/share/tmux-plugins/tmuxPluginContinuum/scripts/continuum_save.sh)";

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

  baseTmuxConf = pkgs.replaceVars ./tmux.conf {
    focusBlock = lib.removeSuffix "\n" (import ./_render.nix { inherit lib actions; });
    pinBlock = lib.removeSuffix "\n" (import ./_pin.nix { inherit lib own enabled; actions = structuralActions; });
    navBlock = lib.removeSuffix "\n" (import ./_nav.nix { inherit lib actions; });
    pluginPath = allPlugins;
    inherit pluginLoader;
    clipboardCmd = clipboardScript;
    zshBin = "${pkgs.zsh}/bin/zsh";
  };

  generatedTmuxConf = pkgs.writeText "tmux.conf" (
    builtins.readFile baseTmuxConf + "\n"
    + concatStringsSep "\n" [
      "# Home Manager overrides from programs.tshmux"
      "set -g @color-yellow \"${cfg.theme.yellow}\""
      "set -g @color-black \"${cfg.theme.black}\""
      "set -g @color-gray-light \"${cfg.theme.grayLight}\""
      "set -g @color-gray-medium \"${cfg.theme.grayMedium}\""
      "set -g @color-gray-dark \"${cfg.theme.grayDark}\""
      "set -g mouse ${if cfg.enableMouse then "on" else "off"}"
      "set -g mode-keys ${if cfg.enableViCopyMode then "vi" else "emacs"}"
      "set -g status-keys ${if cfg.enableViCopyMode then "vi" else "emacs"}"
      "set -g @continuum-restore '${if cfg.enableSessionRestore then "on" else "off"}'"
      "set -g @continuum-save-interval '${toString cfg.sessionRestoreInterval}'"
      "bind -n M-r confirm-before -p \"Restore tmux sessions from last save? (y/n)\" \"run-shell ${pluginSet.tmuxPluginResurrect}/share/tmux-plugins/tmuxPluginResurrect/scripts/restore.sh\""
      "set -g status-position ${cfg.status.position}"
      "set -g status-left \"${cfg.status.left}${optionalString cfg.enableSessionRestore continuumSaveInterp}\""
      "set -g status-right \"${cfg.status.right}\""
      "set -g status-style \"fg=#{@color-yellow},bg=#{@color-black}\""
      "set -g message-style \"fg=#{@color-gray-light},bg=#{@color-black}\""
      "set -g mode-style \"fg=#{@color-gray-dark},bg=#{@color-yellow}\""
      "set -g copy-mode-selection-style \"bg=#{@color-gray-dark}\""
      "set -g pane-border-style \"fg=#{@color-gray-dark}\""
      "set -g pane-active-border-style \"fg=#{@color-gray-medium}\""
    ]
    + optionalString (!cfg.clipboard.enable) ''

      unbind-key -T copy-mode-vi y
      bind-key -T copy-mode-vi y send-keys -X copy-selection-and-cancel
    ''
    + optionalString cfg.enableShellIntegration ''

      set -g default-command "${cfg.defaultShellCommand}"
    ''
    + optionalString (structural != "") "\n${structural}"
    + optionalString (extra != "") ''

      ${extra}
    ''
  );

  tshmuxScript = pkgs.writeShellScriptBin "tshmux" ''
    export PATH=${pkgs.lib.makeBinPath [ pkgs.wl-clipboard pkgs.xclip ]}:$PATH
    exec ${pkgs.tmux}/bin/tmux -f ${generatedTmuxConf} "$@"
  '';

  tshmuxDefaultPackage = pkgs.symlinkJoin {
    name = "tshmux";
    paths = [ tshmuxScript ];
    postBuild = ''
      ln -s $out/bin/tshmux $out/bin/tmux
    '';
  };

  installedPackage = if cfg.setAsDefaultTmux then tshmuxDefaultPackage else tshmuxScript;
in
{
  confText = builtins.readFile generatedTmuxConf;
  conf = generatedTmuxConf;
  packages = optional cfg.installPackage installedPackage;
}
