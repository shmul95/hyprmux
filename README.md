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

## Status

- The flake is self-contained: the old `shmulvim`/`tshmux` inputs were removed in Phase 2 and all
  gates run from fixtures (`tests/fixtures`, regenerated with `scripts/gen-golden.sh`).
- nvim and tmux are wired through the migrated builders and the `programs.hyprmux.{nvim,tmux}` modules;
  there is no tmux fragment injection any more (the focus block is rendered once).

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
  focus fragment once (historical note: Phase 1 injected it twice). The hosts `git status --porcelain` is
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
