{ inputs, ... }: {
  perSystem = { system, ... }: {
    packages.nvim = inputs.shmulvim.packages.${system}.default;
    packages.tmux = inputs.tshmux.packages.${system}.default;
  };
}
