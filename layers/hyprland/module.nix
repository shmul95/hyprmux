# Hyprland layer stub (D8): only the flag (ownership flip) exists in Phase 3.
# Enabling it sets no wayland.windowManager.* options and installs nothing.
{ ... }: {
  flake.hyprmux.homeModules.hyprland = { config, lib, ... }: {
    config = lib.mkIf config.programs.hyprmux.internal.enabled.hyprland { };
  };
}
