# Option declarations for programs.hyprmux.layers.* and programs.hyprmux.internal.*
# (D1). Underscore: ignored by import-tree.
{ lib, config }:
let inherit (lib) mkOption types; in
{
  layers =
    let
      flag = default: description: {
        enable = mkOption { type = types.bool; inherit default description; };
      };
    in
    {
      nvim = flag config.programs.hyprmux.nvim.enable
        "Enable the nvim layer (follows programs.hyprmux.nvim.enable).";
      tmux = flag config.programs.hyprmux.tmux.enable
        "Enable the tmux layer (follows programs.hyprmux.tmux.enable).";
      kitty = flag config.programs.hyprmux.enable
        "Enable the kitty layer (follows the master programs.hyprmux.enable).";
      hyprland = flag false
        "Enable the hyprland layer (stub in Phase 3: only flips ownership, renders nothing).";
    };

  internal = {
    extraActions = mkOption {
      type = types.lazyAttrsOf types.raw;
      default = { };
      internal = true;
      description = "TEST-ONLY hook: extra actions merged into the keymap table. Leave empty.";
    };
    table = mkOption {
      type = types.raw;
      readOnly = true;
      internal = true;
      description = "Effective keymap table (flake actions // extraActions).";
    };
    enabled = mkOption {
      type = types.raw;
      readOnly = true;
      internal = true;
      description = "Effective enabled layer set.";
    };
    ownership = mkOption {
      type = types.raw;
      readOnly = true;
      internal = true;
      description = "Structural action -> owning layer (or null).";
    };
  };
}
