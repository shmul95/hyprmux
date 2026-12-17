# Standalone nvim: static nvf module list -> neovimConfiguration -> neovim.
{ inputs, lib, system, actions }:
let
  pkgs = inputs.nixpkgs.legacyPackages.${system}.extend (import ./_asm-lsp-overlay.nix);
  smartSplits = import ./_smart-splits.nix { inherit lib actions pkgs; };
in
(inputs.nvf.lib.neovimConfiguration {
  inherit pkgs;
  modules = [
    ./_nvf/config.nix
    ./_nvf/theme.nix
    ./_nvf/harpoon.nix
    ./_nvf/telescope.nix
    ./_nvf/treesitter.nix
    ./_nvf/gitsigns.nix
    ./_nvf/snacks.nix
  ] ++ smartSplits ++ [ ./_nvf/harpoon-extension.nix ];
}).neovim
