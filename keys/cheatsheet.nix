# Cheat-sheet wiring (D5 / TABLE-04): registers the pure renderer as
# flake.hyprmux.lib.cheatsheet and builds the default cheat-sheet package.
# `own` is the merged lib attrset (lazyAttrsOf raw): the renderer only forces
# activeBindings/ownerOf, never lib.cheatsheet, so the self-reference through
# the module fixpoint is lazy and cannot recurse.
{ config, lib, ... }: {
  flake.hyprmux.lib.cheatsheet = import ./_cheatsheet.nix {
    inherit lib;
    own = config.flake.hyprmux.lib;
  };

  perSystem = { pkgs, ... }: {
    packages.cheatsheet = pkgs.writeText "hyprmux-cheatsheet.md"
      (config.flake.hyprmux.lib.cheatsheet config.flake.hyprmux.lib.defaultLayers config.flake.hyprmux.actions);
  };
}
