{ inputs, ... }: {
  perSystem = { system, ... }: {
    packages.nvim = inputs.shmulvim.packages.${system}.default;
  };
}
