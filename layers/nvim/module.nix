# HM module: programs.hyprmux.nvim.* (mirror of programs.shmulvim.*).
# Never imports the old shmulvim HM module; the optional legacy extraConfig
# (djinn) is bridged only when that option exists in the evaluation.
{ inputs, config, lib, ... }:
let
  actions = config.flake.hyprmux.actions;
  # Bound in the OUTER let: inside the HM module below, `config` is the
  # home-manager config, which has no `flake` option.
  own = config.flake.hyprmux.lib;
in
{
  flake.hyprmux.homeModules.nvim = { config, lib, pkgs, options, ... }:
    let
      cfg = config.programs.hyprmux.nvim;
      hasLegacy = options.programs ? shmulvim;
      bridged = lib.optionalString (cfg.bridgeLegacyExtraConfig && hasLegacy)
        config.programs.shmulvim.extraConfig;
      extra = lib.concatStringsSep "\n" (lib.filter (s: s != "") [ cfg.extraConfig bridged ]);
      nvfPkgs = pkgs.extend (import ./_asm-lsp-overlay.nix);
      smartSplits = import ./_smart-splits.nix { inherit lib actions pkgs; };
      modules = import ./_hm-modules.nix {
        inherit lib pkgs cfg smartSplits extra own;
        # smart-splits renderer keeps the flake table (byte-identical focus
        # block); structural renderer sees the HM table with extraActions
        # merged in.
        actions = config.programs.hyprmux.internal.table;
        enabled = config.programs.hyprmux.internal.enabled;
      };
    in
    {
      options.programs.hyprmux.nvim = import ./_options.nix { inherit lib config; };

      config = lib.mkIf config.programs.hyprmux.internal.enabled.nvim {
        programs.hyprmux.nvim.finalPackage =
          (inputs.nvf.lib.neovimConfiguration { pkgs = nvfPkgs; inherit modules; }).neovim;
        home.packages = lib.mkIf cfg.installPackage [ cfg.finalPackage ];
        assertions = [
          {
            assertion = !(cfg.installPackage && (if hasLegacy then config.programs.shmulvim.installPackage else false));
            message = "programs.hyprmux.nvim.installPackage and programs.shmulvim.installPackage are both true: bin/nvim would collide in home.packages. Set programs.shmulvim.installPackage = false (keep programs.shmulvim.enable = true so djinn still injects, bridged).";
          }
        ];
      };
    };
}
