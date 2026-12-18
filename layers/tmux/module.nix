# tmux layer HM module: programs.hyprmux.tmux.* (mirror of programs.tshmux.*).
# Never imports the old tshmux HM module; vigil's programs.tshmux.extraConfig is
# bridged only when that option exists in the evaluation.
{ inputs, config, lib, ... }:
let
  actions = config.flake.hyprmux.actions;
  # Bound in the OUTER let: inside the HM module below, `config` is the
  # home-manager config, which has no `flake` option.
  own = config.flake.hyprmux.lib;
in
{
  flake.hyprmux.homeModules.tmux = { config, lib, pkgs, options, ... }:
    let
      cfg = config.programs.hyprmux.tmux;
      hasLegacy = options.programs ? tshmux;
      bridged = lib.optionalString (cfg.bridgeLegacyExtraConfig && hasLegacy)
        config.programs.tshmux.extraConfig;
      extra = lib.concatStringsSep "\n" (lib.filter (s: s != "") [ cfg.extraConfig bridged ]);
      hm = import ./_hm.nix {
        inherit lib pkgs inputs cfg extra actions own;
        # focus renderer keeps the flake table (byte-identical focus block);
        # structural renderer sees the HM table with extraActions merged in.
        structuralActions = config.programs.hyprmux.internal.table;
        enabled = config.programs.hyprmux.internal.enabled;
      };
      legacyEnabled = if hasLegacy then config.programs.tshmux.enable else false;
    in
    {
      options.programs.hyprmux.tmux = import ./_options.nix { inherit lib config; };

      config = lib.mkIf config.programs.hyprmux.internal.enabled.tmux {
        home.file.".tmux.conf".source = hm.conf;
        home.packages = hm.packages;
        assertions = [
          {
            assertion = !(legacyEnabled && cfg.enable);
            message = "programs.tshmux.enable and programs.hyprmux.tmux.enable are both true: ~/.tmux.conf and bin/tmux would collide. Set programs.tshmux.enable = false (vigil's extraConfig is bridged).";
          }
        ];
      };
    };
}
