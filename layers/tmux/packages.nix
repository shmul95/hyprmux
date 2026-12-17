{ inputs, ... }: {
  perSystem = { system, ... }: {
    packages.tmux = inputs.tshmux.packages.${system}.default;
  };
}
