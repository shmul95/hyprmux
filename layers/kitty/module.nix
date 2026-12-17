# kitty layer: strips kitty defaults, keeps copy/paste. mkDefault per key so
# host values still win.
{ config, lib, ... }:
let
  r = import ./_render.nix { inherit lib; actions = config.flake.hyprmux.actions; };
in
{
  flake.hyprmux.homeModules.kitty = { config, lib, ... }:
    let cfg = config.programs.hyprmux; in
    {
      config = lib.mkIf (cfg.internal.enabled.kitty && config.programs.kitty.enable) {
        programs.kitty = {
          settings = lib.mapAttrs (_: lib.mkDefault) r.settings;
          keybindings = lib.mapAttrs (_: lib.mkDefault) r.keybindings;
        };
      };
    };
}
