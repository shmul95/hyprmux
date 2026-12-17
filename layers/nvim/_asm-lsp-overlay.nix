final: prev: {
  asm-lsp = prev.asm-lsp.overrideAttrs (old: {
    buildInputs = (old.buildInputs or [ ]) ++ [ final.zstd ];
  });
}
