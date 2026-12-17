# hyprmux (placeholder name)

One keymap table rendered into stacked layers (nvim < tmux < Hyprland, plus kitty), so the
same Alt keys move and create things at every layer. "hyprmux" is a temporary name; rename
before the first public release.

## Layout

- `keys/` : the keymap table (`actions.nix`) and level ownership (`ownership.nix`).
- `layers/` : per-layer renderers and modules (`tmux`, `nvim`, `kitty`, `core`), plus `checks.nix`
  (byte-identity gates) and `packages.nix` (standalone packages).
- `scripts/` : `drift-kitty.sh` (fixture vs live hosts kitty.nix), `repo04-hosts-check.sh` (REPO-04).
- `_flake/registry.nix` : module registry (`nixosModules.default`, `homeManagerModules.default`).

Run all gates with `nix flake check` (new files must be `git add`ed first: nix only sees tracked files).

## Phase 1 status and deviations

- **tmux injection ordering deviation.** The rendered focus fragment is injected through
  `programs.tshmux.extraConfig`, which lands AFTER plugin load and the "Home Manager overrides"
  section. The original Alt-h/j/k/l block still precedes it in the base tmux.conf (it lives in the
  pinned tshmux) until Phase 2 removes it, so the generated conf contains the block twice.
  Rebinding the same key to the same command is idempotent; equivalence is verified by the
  `tmux-listkeys-equivalent` flake check.
- **nvim is not wired in Phase 1 (D-C).** shmulvim's HM module hard-codes its nvf module list; the
  nvim renderer is proven equal to the shmulvim source (flake check) and `layers/nvim/module.nix`
  is an inert placeholder until Phase 2.
- **`programs.hyprmux.tmux.inject`** (default `true`, D-B): set to `false` to skip the tmux injection.
- Modules never import the tshmux/shmulvim HM modules (D-E); they rely on the host (spine) providing
  `programs.tshmux`.

## REPO-04: hosts consumes hyprmux (without modifying hosts)

`scripts/repo04-hosts-check.sh eval|build` creates a scratch flake in
`${HYPRMUX_SCRATCH:-/tmp/claude-1000/s/415415879899/scratchpad}/hosts-check` that takes `hosts` and
`hyprmux` via `path:` inputs (`hyprmux.inputs.nixpkgs.follows = "hosts/nixpkgs"`) and defines three
configurations: `baseline` (= `hosts.nixosConfigurations.nixos`), and `off` / `on`
(`extendModules` adding `hyprmux.nixosModules.default` plus
`home-manager.users.shmul95.imports = [ hyprmux.homeManagerModules.default ]` with
`programs.hyprmux.enable` false / true).

Result:

- `eval`: **baseline toplevel drvPath == `enable = false` drvPath** (identical store path, so no
  behaviour change when disabled); `enable = true` differs and its generated `.tmux.conf` contains the
  fragment twice (original + injected) versus once for `off`. The hosts `git status --porcelain` is
  identical before and after.
- `build`: `nixos-rebuild build --flake path:<scratch>#{off,on} --no-link` (no sudo; fallback
  `nix build ...toplevel --no-link`); see the exit codes recorded in the plan SUMMARY.

Only `build --no-link` is ever used: never `switch`/`test`, never sudo.

## Post-UAT hosts wiring checklist (hosts was NOT modified in this phase)

1. Add `hyprmux` to `hosts/flake.nix` inputs (with `inputs.nixpkgs.follows = "nixpkgs"`).
2. In the NixOS host config import `inputs.hyprmux.nixosModules.default`.
3. In `home-manager.users.<user>.imports` add `inputs.hyprmux.homeManagerModules.default`.
4. Set `programs.hyprmux.enable = true;` (HM level).
5. Build first (`nixos-rebuild build`), then the user runs `nixos-rebuild test` and the real switch
   (needs sudo; not done by agents). Do not push hosts without confirmation.
