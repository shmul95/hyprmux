# smart-splits render attrset (from the keymap table) + tmux backend plugin module.
# The backend is pinned via fetchFromGitHub (not a flake input).
{ lib, actions, pkgs }:
let
  backendTmux = pkgs.vimUtils.buildVimPlugin {
    pname = "smart-splits-backend-tmux";
    version = "2026-12-17";
    src = pkgs.fetchFromGitHub {
      owner = "smart-splits-nvim";
      repo = "backend-tmux";
      rev = "9e9e6aa9b3eb7a8d3896a993611622ac97abff52";
      hash = "sha256-RcJdM6wFHZOEOK+cXVIT10anktqGgIilPmojFpdY+4g=";
    };
  };
in
[
  (import ./_render.nix { inherit lib actions; })
  # Must be on the runtimepath so require("smart-splits-backend-tmux") resolves.
  { vim.extraPlugins.smart-splits-backend-tmux.package = backendTmux; }
]
