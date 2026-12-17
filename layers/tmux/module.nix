# tmux layer: injects the rendered focus fragment via programs.tshmux.extraConfig.
# Ordering deviation: the fragment lands AFTER plugin load and "Home Manager
# overrides"; the original block still precedes it in the base tmux.conf until
# Phase 2. Rebinding the same key to the same command is idempotent.
# Never imports tshmux/shmulvim HM modules (D-E).
{ config, lib, ... }:
let
  fragment = import ./_render.nix { inherit lib; actions = config.flake.hyprmux.actions; };
in
{
  flake.hyprmux.homeModules.tmux = { config, lib, ... }:
    let cfg = config.programs.hyprmux; in
    {
      config = lib.mkIf (cfg.enable && cfg.tmux.inject) {
        programs.tshmux.extraConfig = fragment;
      };
    };
}
