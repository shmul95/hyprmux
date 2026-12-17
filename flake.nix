{
  description = "hyprmux (placeholder name): one keymap across nvim, tmux, kitty, Hyprland";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:denful/import-tree";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    shmulvim.url = "github:shmul95/shmulvim/10eaed618be7477bc0c62cf1166207d36a2522c4";
    shmulvim.inputs.nixpkgs.follows = "nixpkgs";
    tshmux.url = "github:shmul95/tshmux/a6f64525410f78eb1d221e76686c471c8c277eca";
    tshmux.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    systems = [ "x86_64-linux" "aarch64-linux" ];
    imports = [
      ./_flake/registry.nix
      (inputs.import-tree [ ./keys ./layers ])
    ];
  };
}
