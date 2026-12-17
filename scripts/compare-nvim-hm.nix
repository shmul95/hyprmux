# Evaluation helper for compare-nvim.sh hm. Old module = shmulvim input of the repo.
{ repo, case }:
let
  flake = builtins.getFlake repo;
  inherit (flake.inputs) nixpkgs home-manager shmulvim tshmux;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
  lib = pkgs.lib;
  hmConfig = modules: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = modules ++ [ { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; } ];
  };
  oldMod = shmulvim.homeManagerModules.default;
  # Phase-1 tmux layer still writes programs.tshmux (until plan 05): provide that option like hosts does.
  newMod = { imports = [ flake.homeManagerModules.default tshmux.homeManagerModules.default ]; };
  alt = {
    lazygit.enable = true;
    harpoon.keymaps = { listMarks = "<leader>m"; markFile = "<leader>a"; clearMarks = "<leader>c"; file1 = "<leader>h"; file2 = "<leader>j"; file3 = "<leader>k"; file4 = "<leader>l"; };
    telescope.enable = false;
    gitsigns.enable = false;
    explorer.keymap = "<leader>x";
    clipboard.provider = "wl-copy";
    leader = ",";
    shiftwidth = 2;
    scrolloff = 8;
    theme = { enableColorterm = true; enableItalic = false; };
    languages.list = [ "nix" "rust" ];
    extraConfig = "-- alt-extra";
  };
  oldPkg = cfg: lib.findFirst (p: lib.getName p == "nvf-with-helpers") null
    (hmConfig [ oldMod { programs.shmulvim = { enable = true; installPackage = true; } // cfg; } ]).config.home.packages;
  newCfg = cfg: hmConfig [ newMod { programs.hyprmux = { enable = true; tmux.inject = false; nvim = { installPackage = true; } // cfg; }; } ];
  newPkg = cfg: (newCfg cfg).config.programs.hyprmux.nvim.finalPackage;
  dummyLegacy = extra: { lib, ... }: {
    options.programs.shmulvim = {
      extraConfig = lib.mkOption { type = lib.types.lines; default = ""; };
      installPackage = lib.mkOption { type = lib.types.bool; default = false; };
    };
    config.programs.shmulvim = extra;
  };
in
{
  "old-default" = (oldPkg { }).outPath;
  "new-default" = (newPkg { }).outPath;
  "pkg-default" = newPkg { };
  "old-alt" = (oldPkg alt).outPath;
  "new-alt" = (newPkg alt).outPath;
  "old-bridge" = (oldPkg { extraConfig = "-- djinn bridged"; }).outPath;
  "new-bridge" = ((hmConfig [ newMod (dummyLegacy { extraConfig = "-- djinn bridged"; })
    { programs.hyprmux = { enable = true; tmux.inject = false; nvim.installPackage = true; }; } ]).config.programs.hyprmux.nvim.finalPackage).outPath;
  collision =
    let c = hmConfig [ newMod (dummyLegacy { installPackage = true; })
      { programs.hyprmux = { enable = true; tmux.inject = false; nvim.installPackage = true; }; } ];
    in builtins.concatStringsSep "; " (map (a: a.message) (lib.filter (a: !a.assertion) c.config.assertions));
}.${case}
