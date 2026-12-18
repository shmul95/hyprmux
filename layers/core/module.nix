{ config, ... }:
let
  own = config.flake.hyprmux.lib;
  table0 = config.flake.hyprmux.actions;
in
{
  flake.hyprmux.homeModules.core = { config, lib, ... }:
    let
      cfg = config.programs.hyprmux;
      opts = import ./_options.nix { inherit lib config; };
      enabled = cfg.internal.enabled;
      table = cfg.internal.table;
    in
    {
      options.programs.hyprmux = {
        enable = lib.mkEnableOption "hyprmux keymap";
        inherit (opts) layers internal;
        # Generated cheat-sheet (D5): informational string, hosts may install it;
        # no file is written by default.
        cheatsheet = lib.mkOption {
          type = lib.types.str;
          readOnly = true;
          description = "Generated cheat-sheet (markdown) for the enabled layers.";
        };
      };

      config = {
        programs.hyprmux.cheatsheet = own.cheatsheet enabled table;

        programs.hyprmux.internal = {
          table = table0 // cfg.internal.extraActions;
          enabled = lib.genAttrs [ "nvim" "tmux" "hyprland" "kitty" ] (n: cfg.layers.${n}.enable);
          ownership = lib.mapAttrs (_: a: own.ownerOf enabled a)
            (lib.filterAttrs (_: a: (a.class or "static") == "structural") table);
        };

        assertions =
          let c = own.conflicts enabled table; in
          [
            {
              assertion = c == [ ];
              message = lib.concatStringsSep "\n" (map (x: x.message) c);
            }
          ]
          ++ map
            (n: {
              assertion = false;
              message = "hyprmux: structural action '${n}' has no enabled owning layer";
            })
            (own.unowned enabled table);
      };
    };

  flake.hyprmux.nixosModules.core = { lib, ... }: {
    options.programs.hyprmux.enable = lib.mkEnableOption "hyprmux (inert at NixOS level in Phase 1)";
  };
}
