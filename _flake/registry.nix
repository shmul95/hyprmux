{ lib, config, ... }: {
  options.flake.hyprmux.homeModules = lib.mkOption {
    type = lib.types.attrsOf lib.types.deferredModule;
    default = { };
  };

  options.flake.hyprmux.nixosModules = lib.mkOption {
    type = lib.types.attrsOf lib.types.deferredModule;
    default = { };
  };

  options.flake.hyprmux.actions = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
    description = "The keymap table (pure data), rendered per layer.";
  };

  config.flake.homeManagerModules.default = {
    imports = lib.attrValues config.flake.hyprmux.homeModules;
  };

  config.flake.nixosModules.default = {
    imports = lib.attrValues config.flake.hyprmux.nixosModules;
  };
}
