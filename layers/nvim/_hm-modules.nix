# nvf module builders for the home-manager build (verbatim port of the old
# shmulvim home-manager.nix body, built from cfg values). Differs from the
# standalone build by design; do not unify.
# `actions` feeds the structural renderer (HM internal table with extraActions
# merged in) so fixture actions render in tests only; the smart-splits list
# keeps the flake table (byte-identical focus block).
{ lib, pkgs, cfg, smartSplits, extra, own, enabled ? own.defaultLayers, actions }:
let
  inherit (lib) optional optionalString;

  coreModule = {
    vim = {
      lsp.enable = true;
      lazy.enable = true;

      options = {
        scrolloff = cfg.scrolloff;
      };

      globals = {
        mapleader = cfg.leader;
        shiftwidth = cfg.shiftwidth;
        shmulvim_clipboard_provider = cfg.clipboard.provider;
        shmulvim_clipboard_register = cfg.clipboard.register;
      };

      extraLuaFiles =
        optional cfg.clipboard.enable ./lua/clipboard.lua
        ++ [ ./lua/keymap.lua ];
    };
  };

  themeModule = {
    vim.theme = {
      enable = true;
      name   = cfg.theme.name;
      extraConfig = optionalString (cfg.theme.name == "dracula") ''
        vim.g.dracula_colorterm = ${if cfg.theme.enableColorterm then "1" else "0"}
        vim.g.dracula_italic = ${if cfg.theme.enableItalic then "true" else "false"}
      '';
    };
  };

  lazygitModule = {
    vim.terminal.toggleterm = {
      enable = true;
      lazygit = {
        enable          = true;
        package         = pkgs.lazygit;
        mappings.open   = cfg.lazygit.keymap;
        direction       = cfg.lazygit.direction;
      };
    };
  };

  harpoonModule = {
    vim.navigation.harpoon = {
      enable   = true;
      mappings = {
        listMarks  = cfg.harpoon.keymaps.listMarks;
        markFile   = cfg.harpoon.keymaps.markFile;
        clearMarks = cfg.harpoon.keymaps.clearMarks;
        file1      = cfg.harpoon.keymaps.file1;
        file2      = cfg.harpoon.keymaps.file2;
        file3      = cfg.harpoon.keymaps.file3;
        file4      = cfg.harpoon.keymaps.file4;
      };
    };
  };

  # Inlined from nix/harpoon-extension.nix — must stay a function so nvf's
  # module system resolves lib.nvim.binds correctly.
  harpoonExtensionModule = { config, lib, ... }: {
    options.vim.navigation.harpoon.mappings = {
      # nvf's mkMappingOption now takes the plugin name first
      # (pluginName: description: default: ...). The old two-argument call
      # returns a partially applied function instead of an option, which
      # surfaces as "trying to define a value of type string rather than an
      # attribute set for vim.navigation.harpoon.mappings.clearMarks".
      clearMarks = lib.nvim.binds.mkMappingOption
        "Harpoon"
        "Clear all marks [Harpoon]"
        cfg.harpoon.keymaps.clearMarks;
    };
    config = lib.mkIf config.vim.navigation.harpoon.enable {
      vim.lazy.plugins.harpoon = {
        keys = [
          (lib.nvim.binds.mkKeymap "n"
            config.vim.navigation.harpoon.mappings.clearMarks
            # harpoon2 API — the old `require('harpoon.mark').clear_all()`
            # targets harpoon v1, whose submodules don't exist here.
            "<Cmd>lua require('harpoon'):list():clear()<CR>"
            { desc = "Clear Marks [Harpoon]"; })
        ];
      };
    };
  };

  telescopeModule = {
    vim.telescope = {
      enable   = true;
      mappings = {
        findFiles  = cfg.telescope.keymaps.findFiles;
        liveGrep   = cfg.telescope.keymaps.liveGrep;
        buffers    = cfg.telescope.keymaps.buffers;
        # Explicitly disable all other built-in telescope mappings
        findProjects         = null;
        helpTags             = null;
        open                 = null;
        resume               = null;
        gitFiles             = null;
        gitCommits           = null;
        gitBufferCommits     = null;
        gitBranches          = null;
        gitStatus            = null;
        gitStash             = null;
        lspDocumentSymbols   = null;
        lspWorkspaceSymbols  = null;
        lspReferences        = null;
        lspImplementations   = null;
        lspDefinitions       = null;
        lspTypeDefinitions   = null;
        diagnostics          = null;
        treesitter           = null;
      };
    };
  };

  treesitterModule = {
    vim.languages = {
      enableTreesitter = cfg.languages.enableTreesitter;
      nix.enable       = builtins.elem "nix"      cfg.languages.list;
      python.enable    = builtins.elem "python"   cfg.languages.list;
      clang.enable     = builtins.elem "clang"    cfg.languages.list;
      rust.enable      = builtins.elem "rust"     cfg.languages.list;
      bash.enable      = builtins.elem "bash"     cfg.languages.list;
      assembly.enable  = builtins.elem "assembly" cfg.languages.list;
      haskell.enable   = builtins.elem "haskell"  cfg.languages.list;
    };
  };

  gitsignsModule = {
    vim.git = {
      enable         = true;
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
  };

  explorerModule = {
    vim.extraPlugins = {
      snacks-nvim = {
        package = pkgs.vimPlugins.snacks-nvim;
        setup   = /* lua */ ''
          require('snacks').setup({
            explorer = { enabled = true },
            picker   = {
              enabled = true,
              sources = {
                explorer = {
                  auto_close = true,
                  jump = { close = true },
                },
              },
            },
          })

          vim.keymap.set("n", "${cfg.explorer.keymap}", function()
            Snacks.explorer()
          end, { desc = "Toggle file explorer" })
        '';
      };
    };
  };

  extraConfigModule = {
    vim.luaConfigRC.shmulvim-extra = extra;
  };

  # Structural keymaps by ownership (03-04). Appended only when non-empty so
  # the module list — and the derivation — is unchanged for the real table.
  structural = import ./_structural.nix { inherit lib own enabled actions; };

in
[ coreModule themeModule treesitterModule ] ++ smartSplits
++ optional cfg.lazygit.enable  lazygitModule
++ optional cfg.harpoon.enable  harpoonModule
++ optional cfg.harpoon.enable  harpoonExtensionModule
++ optional cfg.telescope.enable telescopeModule
++ optional cfg.gitsigns.enable  gitsignsModule
++ optional cfg.explorer.enable  explorerModule
++ optional (extra != "") extraConfigModule
++ optional (structural != { }) structural
