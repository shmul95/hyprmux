{ ... }: {
  flake.hyprmux.homeModules.core = { lib, ... }: {
    options.programs.hyprmux.enable = lib.mkEnableOption "hyprmux keymap";
  };

  flake.hyprmux.nixosModules.core = { lib, ... }: {
    options.programs.hyprmux.enable = lib.mkEnableOption "hyprmux (inert at NixOS level in Phase 1)";
  };
}
