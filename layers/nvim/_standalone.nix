# Standalone nvim: static nvf module list -> neovimConfiguration -> neovim.
# Structural keymaps are appended only when the table produces any (never for
# the real default table), and the whole table must pass assertNoConflicts
# (TABLE-05).
{ inputs, lib, system, actions, own, enabled ? own.defaultLayers }:
let
  pkgs = inputs.nixpkgs.legacyPackages.${system}.extend (import ./_asm-lsp-overlay.nix);
  smartSplits = import ./_smart-splits.nix { inherit lib actions pkgs; };
  structural = import ./_structural.nix { inherit lib own enabled actions; };
  result = (inputs.nvf.lib.neovimConfiguration {
    inherit pkgs;
    modules = [
      ./_nvf/config.nix
      ./_nvf/theme.nix
      ./_nvf/harpoon.nix
      ./_nvf/telescope.nix
      ./_nvf/treesitter.nix
      ./_nvf/gitsigns.nix
      ./_nvf/snacks.nix
    ] ++ smartSplits ++ [ ./_nvf/harpoon-extension.nix ]
      ++ lib.optional (structural != { }) structural;
  }).neovim;
in
# TABLE-05: force the conflict gate before the package can be used.
builtins.seq (own.assertNoConflicts enabled actions) result
