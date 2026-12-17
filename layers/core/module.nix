{ ... }: {
  flake.hyprmux.homeModules.core = { lib, ... }: {
    options.programs.hyprmux = {
      enable = lib.mkEnableOption "hyprmux keymap";
      tmux.inject = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Append the rendered tmux focus fragment via programs.tshmux.extraConfig";
      };
    };
  };

  flake.hyprmux.nixosModules.core = { lib, ... }: {
    options.programs.hyprmux.enable = lib.mkEnableOption "hyprmux (inert at NixOS level in Phase 1)";
  };
}
