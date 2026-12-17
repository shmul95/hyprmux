{ inputs, config, ... }: {
  perSystem = { system, lib, ... }: {
    packages.tmux = import ./_standalone.nix {
      inherit inputs lib;
      pkgs = inputs.nixpkgs.legacyPackages.${system};
      actions = config.flake.hyprmux.actions;
    };
  };
}
