{ pkgs, lib, ... }:
{
  vim.languages = {
    enableTreesitter = true;

    nix.enable = true;
    python.enable = true;
    clang.enable = true;
    rust.enable = true;
    bash.enable = true;
    # haskell.enable = true;  # Disabled to save ~13GB (HLS + toolchain)
    # assembly.enable = true;  # Disabled: asm-lsp rarely used; enable per project (also fails to build standalone: needs libzstd)
  };
}
