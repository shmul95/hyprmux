# Evaluation helper for compare-tmux.sh hm. Old module = tshmux input of the repo.
{ repo, case }:
let
  flake = builtins.getFlake repo;
  inherit (flake.inputs) nixpkgs home-manager tshmux;
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
  lib = pkgs.lib;
  hmConfig = modules: home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = modules ++ [ { home = { username = "u"; homeDirectory = "/home/u"; stateVersion = "24.11"; }; } ];
  };
  oldMod = tshmux.homeManagerModules.default;
  newMod = { imports = [ flake.homeManagerModules.default ]; };
  alt = {
    enableMouse = false;
    enableViCopyMode = false;
    enableSessionRestore = false;
    sessionRestoreInterval = 15;
    clipboard.enable = false;
    status.position = "bottom";
    status.right = "%H:%M";
    theme.yellow = "#FF0000";
    enableShellIntegration = false;
    extraConfig = "set -g @x 1";
  };
  vigilText = ''run-shell "/x/vigil.tmux"'';
  oldCfg = cfg: hmConfig [ oldMod { programs.tshmux = { enable = true; } // cfg; } ];
  newCfg = cfg: hmConfig [ newMod { programs.hyprmux = { enable = true; tmux = cfg; }; } ];
  # new side: a stand-in for the old option, as vigil sees it
  dummyLegacy = extra: { lib, ... }: {
    options.programs.tshmux = {
      enable = lib.mkOption { type = lib.types.bool; default = false; };
      installPackage = lib.mkOption { type = lib.types.bool; default = true; };
      extraConfig = lib.mkOption { type = lib.types.lines; default = ""; };
    };
    config.programs.tshmux = extra;
  };
  conf = c: c.config.home.file.".tmux.conf".source;
  pkgOf = c: lib.findFirst (p: lib.getName p == "tshmux") null c.config.home.packages;
  bridgeNew = newMod: hmConfig [ newMod (dummyLegacy { extraConfig = lib.mkAfter vigilText; })
    { programs.hyprmux.enable = true; } ];
  msgs = c: builtins.concatStringsSep "; " (map (a: a.message) (lib.filter (a: !a.assertion) c.config.assertions));
in
{
  "old-default" = (conf (oldCfg { })).outPath;
  "new-default" = (conf (newCfg { })).outPath;
  "old-pkg" = (pkgOf (oldCfg { })).outPath;
  "new-pkg" = (pkgOf (newCfg { })).outPath;
  "old-alt" = (conf (oldCfg alt)).outPath;
  "new-alt" = (conf (newCfg alt)).outPath;
  "old-bridge" = (conf (oldCfg { extraConfig = lib.mkAfter vigilText; })).outPath;
  "new-bridge" = (conf (bridgeNew newMod)).outPath;
  "new-default-file" = conf (newCfg { });
  collision = msgs (hmConfig [ newMod (dummyLegacy { enable = true; installPackage = false; })
    { programs.hyprmux.enable = true; } ]);
}.${case}
