# tmux layer HM module: programs.hyprmux.tmux.* (mirror of programs.tshmux.*).
# Never imports the old tshmux HM module; vigil's programs.tshmux.extraConfig is
# bridged only when that option exists in the evaluation.
{ inputs, config, lib, ... }:
let
  actions = config.flake.hyprmux.actions;
in
{
  flake.hyprmux.homeModules.tmux = { config, lib, pkgs, options, ... }:
    let
      cfg = config.programs.hyprmux.tmux;
      hasLegacy = options.programs ? tshmux;
      bridged = lib.optionalString (cfg.bridgeLegacyExtraConfig && hasLegacy)
        config.programs.tshmux.extraConfig;
      extra = lib.concatStringsSep "\n" (lib.filter (s: s != "") [ cfg.extraConfig bridged ]);
      hm = import ./_hm.nix { inherit lib pkgs inputs cfg actions extra; };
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
