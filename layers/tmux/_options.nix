# Option declarations for programs.hyprmux.tmux, mirroring programs.tshmux
# (names, types, defaults) plus enable default and bridgeLegacyExtraConfig.
{ lib, config }:
let inherit (lib) mkEnableOption mkOption types; in
{
  enable = mkOption {
    type = types.bool;
    default = config.programs.hyprmux.enable;
    description = "Enable hyprmux tmux (defaults to the master programs.hyprmux.enable).";
  };

  installPackage = mkOption {
    type = types.bool;
    default = true;
    description = "Install the tshmux wrapper package.";
  };

  setAsDefaultTmux = mkOption {
    type = types.bool;
    default = true;
    description = "Expose tshmux as both `tshmux` and `tmux` when installed.";
  };

  enableShellIntegration = mkOption {
    type = types.bool;
    default = true;
    description = "Set tmux panes to start an interactive login shell.";
  };

  defaultShellCommand = mkOption {
    type = types.str;
    default = "$" + "{SHELL} -l";
    description = "Command used for new tmux panes when shell integration is enabled.";
  };

  enableMouse = mkOption { type = types.bool; default = true; };
  enableViCopyMode = mkOption { type = types.bool; default = true; };
  enableSessionRestore = mkOption { type = types.bool; default = true; };

  sessionRestoreInterval = mkOption {
    type = types.ints.positive;
    default = 5;
    description = "Minutes between tmux-continuum automatic saves.";
  };

  clipboard.enable = mkOption {
    type = types.bool;
    default = true;
    description = "Copy yanks to the system clipboard.";
  };

  status.position = mkOption {
    type = types.enum [ "top" "bottom" ];
    default = "top";
  };

  status.left = mkOption {
    type = types.str;
    default = "#[fg=#{@color-yellow},bold]\\[#S\\]#[fg=#{@color-gray-light},bold] | ";
  };

  status.right = mkOption {
    type = types.str;
    default = "";
  };

  theme = {
    yellow = mkOption { type = types.str; default = "#FFDF32"; };
    black = mkOption { type = types.str; default = "#000000"; };
    grayLight = mkOption { type = types.str; default = "#D8DEE9"; };
    grayMedium = mkOption { type = types.str; default = "#ABB2BF"; };
    grayDark = mkOption { type = types.str; default = "#3B4252"; };
  };

  extraConfig = mkOption {
    type = types.lines;
    default = "";
    description = "Extra tmux configuration appended after tshmux defaults.";
  };

  bridgeLegacyExtraConfig = mkOption {
    type = types.bool;
    default = true;
    description = "Forward programs.tshmux.extraConfig (e.g. injected by vigil) when that option exists.";
  };
}
