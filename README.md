# hyprmux (placeholder name)

One keymap table rendered into stacked layers (nvim < tmux < Hyprland, plus kitty), so the
same Alt keys move and create things at every layer. "hyprmux" is a temporary name; rename
before the first public release.

## Status

Phase 2 (content migration) is done in this repo: the shmulvim and tshmux content now lives in
`layers/nvim` and `layers/tmux`, and the old `shmulvim`/`tshmux` flake inputs are removed. The flake
is self-contained; all gates run from fixtures. **hosts was NOT modified**: switching hosts/spine/zshmul
over and archiving the old repos is a manual, post-UAT step described in `MIGRATION-CHECKLIST.md`
(written, NOT EXECUTED).

## Layout

- `keys/` : the keymap table (`actions.nix`) and level ownership (`ownership.nix`).
- `layers/core` : master `programs.hyprmux.enable` option.
- `layers/nvim` : nvf-based Neovim builder, standalone package and HM module (`programs.hyprmux.nvim.*`), Lua helpers.
- `layers/tmux` : tmux conf renderer, standalone package and HM module (`programs.hyprmux.tmux.*`).
- `layers/kitty` : kitty config renderer.
- `layers/checks.nix`, `layers/golden-checks.nix`, `layers/*/checks.nix` : the gates.
- `tests/fixtures` : frozen golden outputs (nvim lua, tmux conf, clipboard scripts, kitty.nix, pinned revs).
- `scripts/` : `gen-golden.sh`, `guard.sh`, `drift-kitty.sh`, `repo04-hosts-check.sh`.
- `_flake/registry.nix` : module registry (`nixosModules.default`, `homeManagerModules.default`).

Each tool has two builders (standalone package vs Home Manager module); their outputs differ by design.

## Gates

`nix flake check` runs: golden (nvim/tmux vs fixtures), pins, clipboard-scripts, insert-maps, focus-once,
listkeys, kitty (and a positive control). New files must be `git add`ed first: nix only sees tracked files.

## Fixture workflow

- `scripts/gen-golden.sh --verify` checks that the fixtures still match what the builders produce.
- `scripts/gen-golden.sh --accept` rewrites the fixtures: only after a reviewed nixpkgs/nvf bump, and
  review the fixture diff before committing.

## Layers and ownership (Phase 3)

Each layer is switched by `programs.hyprmux.layers.{nvim,tmux,hyprland,kitty}.enable`. Defaults:
`nvim`/`tmux` follow the old `programs.hyprmux.{nvim,tmux}.enable` (old names keep working), `kitty`
follows the master `programs.hyprmux.enable`, `hyprland` defaults to false (a stub until Phase 6:
setting `layers.hyprland.enable = true` flips structural ownership but renders nothing yet).

The keymap table (`keys/actions.nix`) gives every action a `class` (`nav` or `structural`), a `level`,
per-layer `bindings.<layer> = [ { key; context; } ]` and per-layer `cmd.<layer>` strings. Ownership
order is nvim < tmux < hyprland:

- `nav` actions are a chain: every enabled layer with a binding binds them (inner first, passes
  outward at the edge).
- `structural` actions are owned by the outermost enabled layer that has a binding for them; inner
  enabled layers still bind them but behind a runtime guard (`$HYPRLAND_INSTANCE_SIGNATURE` between
  tmux and Hyprland, `$TMUX` between nvim and tmux) so the outer layer, when present at runtime,
  acts instead. A disabled layer never binds anything.
- kitty is static (no ownership; its renderer is unconditional).

Conflicts are detected at eval time; two different actions on the same (layer, context, key) fail
the Home Manager evaluation and the standalone builders with e.g.
`hyprmux: key conflict in layer 'tmux', context 'root', key 'M-F8': actions 'clashA' and 'clashB'`.

The generated cheat-sheet (markdown, one row per active binding: action, level, class, owner, layer,
context, key, mode) is exposed as `packages.cheatsheet` and as the read-only
`programs.hyprmux.cheatsheet` option.

The ownership/guard machinery is exercised by **test-only fixture actions** injected through
`programs.hyprmux.internal.extraActions` (HM) or the standalone builders' `actions`/`enabled`
arguments, defined in `tests/fixtures/actions-test.nix` and never part of any default output. The
runtime proofs are the `checks.*-structural-runtime` flake checks (throwaway `tmux -L` server with a
pty client, headless nvim); `scripts/layer-runtime-tmux.sh` runs the tmux proof manually against a
rendered conf. The headless end-to-end case (nvim + tmux on, kitty and hyprland off) is pinned by
the `checks.headless-*` checks (eval, tmux conf load in an empty environment, headless nvim init
load).

## Options and the extraConfig bridge

Namespaces: `programs.hyprmux.enable` (master) and `programs.hyprmux.{nvim,tmux}.*`, mirroring
`programs.shmulvim.*` and `programs.tshmux.*` option for option. `nvim.installPackage` defaults to false,
`tmux.installPackage` to true (as in the old modules).

djinn (nvim) and vigil (tmux) still inject through `programs.shmulvim.extraConfig` and
`programs.tshmux.extraConfig`. When those options exist in the evaluation, `bridgeLegacyExtraConfig`
(default true) appends them to `programs.hyprmux.{nvim,tmux}.extraConfig`, so nothing has to change in
djinn or vigil. Transition config (what hosts needs):

```nix
programs.hyprmux = { enable = true; nvim = { /* mirrored options */ installPackage = true; }; tmux = { /* mirrored */ }; };
programs.tshmux.enable = lib.mkForce false;           # avoids ~/.tmux.conf and bin/tmux collision
programs.shmulvim.installPackage = lib.mkForce false; # keep enable = true so djinn still injects
```

Assertions fire if both old and new would install the same thing.

## REPO-04: hosts consumes hyprmux (without modifying hosts)

`scripts/repo04-hosts-check.sh eval|build` creates a scratch flake in
`${HYPRMUX_SCRATCH}/hosts-check` that takes `hosts` and `hyprmux` via `path:` inputs
(`hyprmux.inputs.nixpkgs.follows = "hosts/nixpkgs"`) and defines `baseline`
(= `hosts.nixosConfigurations.nixos`), `off` (`programs.hyprmux.enable = false`) and `on` (hyprmux
nvim/tmux enabled with every option explicitly mirrored from shmulvim/tshmux, extraConfig NOT copied,
old tshmux disabled, shmulvim installPackage off). It refreshes the scratch lock for hyprmux on every run.

Result (2026-12-17):

- `eval`: baseline toplevel drvPath == `off` drvPath; `.tmux.conf` outPath and the `nvf-with-helpers`
  package outPath of `on` are **identical** to baseline (so the bridged djinn and vigil extraConfig
  reproduce the current output byte for byte); `guard.sh check` shows hosts, spine, zshmul, djinn.nvim,
  vigil unchanged.
- `build`: `nixos-rebuild build --flake path:<scratch>#{off,on} --no-link` (no sudo; fallback
  `nix build ...toplevel --no-link`) succeeded; see the plan SUMMARY.

Only `build --no-link` is ever used: never `switch`/`test`, never sudo.

## Known bug-for-bug items (kept from the old repos)

- Standalone tmux plugin loader is dead (runs non-existent `tmuxPlugin*.tmux` entry files; the HM variant is correct).
- Stale comment inside the tmux focus block (mentions `at_edge = stop` in shmulvim).
- smart-splits loads lazily under nvf; it must load at startup for `@pane-is-vim`.

## Migration of the live setup

See `MIGRATION-CHECKLIST.md` (manual; not executed by the migration phase). Hosts wiring in short:
add the `hyprmux` input (`inputs.nixpkgs.follows = "nixpkgs"`), import `nixosModules.default` and
`homeManagerModules.default`, set `programs.hyprmux.*` as above, run `nixos-rebuild build`, then
`test` and `switch` yourself (sudo). Do not push hosts without confirmation.
