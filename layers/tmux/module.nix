# tmux layer HM module: programs.hyprmux.tmux.* (mirror of programs.tshmux.*).
# Never imports the old tshmux HM module; vigil's programs.tshmux.extraConfig is
# bridged only when that option exists in the evaluation, and with tshmux off
# hyprmux takes over tshmux's vigil cascade (see vigilLine below).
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
      # vigil.tmux only writes its run-shell into programs.tshmux.extraConfig while
      # tshmux is enabled, and tshmux cascades vigil-tmux.enable off with itself
      # (mkDefault). Once tshmux is off and hyprmux takes over, hyprmux carries
      # that cascade: vigil-tmux follows programs.tshmux.vigil.enable and its
      # plugin line is injected here (at the end, where tshmux put it).
      hasVigil = options.programs ? "vigil-tmux";
      takeOverVigil = cfg.bridgeLegacyExtraConfig && hasVigil && !legacyEnabled;
      vigilLine = lib.optionalString (takeOverVigil && config.programs."vigil-tmux".enable) ''
        run-shell "${config.programs."vigil-tmux".package}/share/tmux-plugins/vigil/vigil.tmux"
      '';
      extra = lib.concatStringsSep "\n" (lib.filter (s: s != "") [ cfg.extraConfig bridged vigilLine ]);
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

      config = lib.mkMerge [
        (lib.mkIf config.programs.hyprmux.internal.enabled.tmux {
          home.file.".tmux.conf".source = hm.conf;
          home.packages = hm.packages;
          assertions = [
            {
              assertion = !(legacyEnabled && cfg.enable);
              message = "programs.tshmux.enable and programs.hyprmux.tmux.enable are both true: ~/.tmux.conf and bin/tmux would collide. Set programs.tshmux.enable = false (vigil's extraConfig is bridged).";
            }
          ];
        })
        # Beats tshmux's mkDefault cascade, loses to an explicit user value.
        (lib.optionalAttrs (hasVigil && hasLegacy && options.programs.tshmux ? vigil) {
          programs."vigil-tmux".enable = lib.mkIf (config.programs.hyprmux.internal.enabled.tmux && takeOverVigil)
            (lib.mkOverride 900 config.programs.tshmux.vigil.enable);
        })
      ];
    };
}
