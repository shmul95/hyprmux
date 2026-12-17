{ config, lib, ... }:
let
  # nvf's mkMappingOption now takes (pluginName: description: default: ...).
  inherit (lib.nvim.binds) mkMappingOption mkKeymap;
  inherit (lib.modules) mkIf;
in {
  options.vim.navigation.harpoon.mappings = {
    clearMarks = mkMappingOption "Harpoon" "Clear all marks [Harpoon]" "<leader>c";
  };

  config = mkIf config.vim.navigation.harpoon.enable {
    vim.lazy.plugins.harpoon = {
      keys = [
        (mkKeymap "n"
          config.vim.navigation.harpoon.mappings.clearMarks
          # harpoon2 list API (the harpoon v1 mark module is gone).
          "<Cmd>lua require('harpoon'):list():clear()<CR>"
          { desc = "Clear Marks [Harpoon]"; })
      ];
    };
  };
}
