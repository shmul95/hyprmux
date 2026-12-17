# Option declarations for programs.hyprmux.nvim, mirroring programs.shmulvim.
{ lib, config }:
let inherit (lib) mkOption types; in
{
  enable = mkOption {
    type = types.bool;
    default = config.programs.hyprmux.enable;
    description = "Enable hyprmux nvim (defaults to the master programs.hyprmux.enable).";
  };

  installPackage = mkOption {
    type    = types.bool;
    default = false;
    description = "Install the shmulvim Neovim package into home.packages.";
  };

  clipboard = {
    enable = mkOption {
      type    = types.bool;
      default = true;
    };
    provider = mkOption {
      type    = types.enum [ "auto" "wl-copy" "xclip" "clip.exe" "win32yank.exe" ];
      default = "auto";
      description = "Clipboard provider. `auto` prefers Windows clipboard on WSL, then Wayland, then xclip.";
    };
    register = mkOption {
      type    = types.str;
      default = "unnamedplus";
    };
  };

  leader = mkOption {
    type    = types.str;
    default = " ";
    description = "The Neovim leader key.";
  };

  shiftwidth = mkOption {
    type    = types.int;
    default = 4;
  };

  scrolloff = mkOption {
    type    = types.int;
    default = 5;
  };

  theme = {
    name = mkOption {
      type    = types.str;
      default = "dracula";
    };
    enableItalic = mkOption {
      type    = types.bool;
      default = true;
      description = "Enable italic text in dracula theme.";
    };
    enableColorterm = mkOption {
      type    = types.bool;
      default = false;
      description = "Enable dracula_colorterm (set to false for most terminals).";
    };
  };

  languages = {
    list = mkOption {
      type    = types.listOf (types.enum [
        "nix" "python" "clang" "rust" "bash" "assembly" "haskell"
      ]);
      default = [ "nix" "python" "clang" "rust" "bash" ];
      description = ''
        Programming languages to enable (LSP + treesitter).
        Note: haskell pulls ~13 GB of HLS toolchain, and assembly (asm-lsp) is off by default; add either per host/project when needed.
      '';
    };
    enableTreesitter = mkOption {
      type    = types.bool;
      default = true;
    };
  };

  lazygit = {
    enable    = mkOption { type = types.bool; default = false; };
    keymap    = mkOption { type = types.str;  default = "<leader>g"; };
    direction = mkOption {
      type    = types.enum [ "float" "horizontal" "vertical" ];
      default = "float";
    };
  };

  harpoon = {
    enable  = mkOption { type = types.bool; default = true; };
    keymaps = mkOption {
      type    = types.attrsOf types.str;
      default = {
        listMarks  = "<leader>m";
        markFile   = "<leader>n";
        clearMarks = "<leader>c";
        file1      = "<leader>h";
        file2      = "<leader>j";
        file3      = "<leader>k";
        file4      = "<leader>l";
      };
    };
  };

  telescope = {
    enable  = mkOption { type = types.bool; default = true; };
    keymaps = mkOption {
      type    = types.attrsOf types.str;
      default = {
        findFiles = "<leader>f";
        liveGrep  = "<leader>r";
        buffers   = "<leader>b";
      };
    };
  };

  gitsigns = {
    enable = mkOption { type = types.bool; default = true; };
  };

  explorer = {
    enable = mkOption { type = types.bool; default = true; };
    keymap = mkOption { type = types.str;  default = "<leader>e"; };
  };

  extraConfig = mkOption {
    type    = types.lines;
    default = "";
    description = "Extra Lua configuration appended after shmulvim setup.";
  };

  bridgeLegacyExtraConfig = mkOption {
    type = types.bool;
    default = true;
    description = "Forward programs.shmulvim.extraConfig (e.g. injected by djinn) when that option exists.";
  };

  finalPackage = mkOption {
    type = types.package;
    readOnly = true;
    internal = true;
    description = "The built Neovim package.";
  };
}
