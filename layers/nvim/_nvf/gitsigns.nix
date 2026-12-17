{ pkgs, lib, ... }:
{
  vim.git = {
    enable = true;
    gitsigns = {
      enable = true;
      mappings = {
        stageHunk = null;
        resetHunk = null;
        undoStageHunk = null;
        stageBuffer = null;
        resetBuffer = null;
        previewHunk = null;
        blameLine = null;
        diffThis = null;
        diffProject = null;
      };
    };
  };
}