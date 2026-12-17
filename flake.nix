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
    nvf.url = "github:notashelf/nvf/dd06c9b6aac414bf7cd7594b27108439f5caa95b";
    tmuxPluginSensible = { url = "github:tmux-plugins/tmux-sensible/25cb91f42d020f675bb0a2ce3fbd3a5d96119efa"; flake = false; };
    tmuxPluginContinuum = { url = "github:tmux-plugins/tmux-continuum/0698e8f4b17d6454c71bf5212895ec055c578da0"; flake = false; };
    tmuxPluginYank = { url = "github:tmux-plugins/tmux-yank/acfd36e4fcba99f8310a7dfb432111c242fe7392"; flake = false; };
    tmuxPluginResurrect = { url = "github:tmux-plugins/tmux-resurrect/cff343cf9e81983d3da0c8562b01616f12e8d548"; flake = false; };
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    systems = [ "x86_64-linux" "aarch64-linux" ];
    imports = [
      ./_flake/registry.nix
      (inputs.import-tree [ ./keys ./layers ])
    ];
  };
}
