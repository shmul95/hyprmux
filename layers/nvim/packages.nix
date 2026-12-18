{ inputs, config, ... }: {
  perSystem = { system, lib, ... }: {
    packages.nvim = import ./_standalone.nix {
      inherit inputs lib system;
      actions = config.flake.hyprmux.actions;
      own = config.flake.hyprmux.lib;
    };
  };
}
