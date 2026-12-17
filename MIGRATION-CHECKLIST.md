# Migration checklist (MIG-03)

**NOT EXECUTED: this checklist is a plan for the user, run after UAT; nothing here was applied by Phase 2.**

Pinned sources: shmulvim `10eaed6`, tshmux `a6f6452`.

## 1. Preconditions

- hyprmux `nix flake check` is green from fixtures only (no old-repo inputs).
- hosts scratch proof is green: `scripts/repo04-hosts-check.sh eval` then `build`.
- User runs `nixos-rebuild test` first, then `switch` (user-run, needs sudo).

## 2. Transition configuration for hosts (renamed namespace)

- `programs.tshmux.enable = false;`
- `programs.shmulvim.installPackage = false;` but keep `programs.shmulvim.enable = true;` so djinn still injects (bridged by `programs.hyprmux.{nvim,tmux}.bridgeLegacyExtraConfig`).
- `programs.hyprmux.enable = true;` plus mirrored options.

## 3. References to remove, per repo

- **spine**: `flake.nix` inputs `tshmux`, `shmulvim`, `zshmul.inputs.tshmux.follows`; `modules/shmulvim.nix`, `modules/tshmux.nix`; `modules/zshmul.nix` list restated without tshmux; `modules/checks.nix`; `cli/spine.sh`; `cli/tests/{status.sh,_fixture.sh}`; `CLAUDE.md`; `flake.lock`.
- **shmulrc/zshmul**: input `tshmux`; `packages.nix` default list; `home-manager.nix` autostart of `tshmux` (the bin name `tshmux` is kept by the new standalone/HM builds, so autostart keeps working until retargeted).
- **djinn.nvim**: `home-manager.nix` writes `programs.shmulvim.extraConfig` and reads `.enable`; flake input `shmulvim`. Retarget to `programs.hyprmux.nvim.extraConfig`.
- **vigil**: `home-manager.nix` writes `programs.tshmux.extraConfig`. Retarget to `programs.hyprmux.tmux.extraConfig`.
- **hosts** and **hosts-int**: `flake.lock` transitive nodes (update after the spine changes).
- Docs: mentions in `shmulcode*/docs/CONSUMER-MIGRATION.md`.
- Note: the duplicate stale working copy `~/Repositories/shmulvim` (HEAD 996b449) is not the pinned source.

## 4. Archive steps (user-run, repos shmulvim and tshmux)

1. Confirm `grep -r 'shmulvim\|tshmux'` is clean in the repos listed above.
2. Tag the pinned revs (shmulvim `10eaed6`, tshmux `a6f6452`).
3. Archive both on GitHub.
4. Re-baseline note: `scripts/gen-golden.sh --accept` fetches the pinned old revs. Archived repos stay fetchable; fall back to local clones via `--override-input`.

## 5. Intentionally dropped / not migrated

- shmulvim `nix/lazygit.nix`, `nix/monokai.nix` (dead in `10eaed6`), `flake.lock`, README, `.claude/`.
- tpm input; flake-utils / systems.

## 6. Known bug-for-bug items kept for a later phase

- Standalone tmux `pluginLoader` runs non-existent `tmuxPlugin*.tmux` entry files (the HM variant uses the correct names).
- Stale comment text inside the focus block ("kept in step with at_edge = stop in shmulvim/nix/smart-splits.nix").
- smart-splits loads lazily under nvf; it must load at startup for `@pane-is-vim` (Phase 3/4).
- Standalone vs HM outputs differ by design.

## Verification after executing

- `grep -rn 'shmulvim\|tshmux'` over spine, zshmul, djinn.nvim, vigil, hosts shows no live references.
- `nix flake check` in hyprmux is green.
- hosts: `nixos-rebuild build` succeeds, then `test`, then `switch`.
- `scripts/guard.sh check` shows no unexpected foreign changes before and after.

## Status (2026-12-17)

- Evidence against the real hosts configuration (scratch flake, hosts untouched): with hyprmux nvim/tmux
  enabled (options mirrored explicitly, extraConfig bridged from djinn and vigil, old tshmux disabled,
  shmulvim installPackage off), the `.tmux.conf` outPath and the `nvf-with-helpers` outPath equal the
  baseline values; `programs.hyprmux.enable = false` leaves the toplevel drvPath equal to baseline.
- `scripts/repo04-hosts-check.sh eval` exit 0; `scripts/repo04-hosts-check.sh build` exit 0
  (`nixos-rebuild build --no-link` for both `off` and `on`).
- NOT EXECUTED: no step of this checklist was run. No hosts/spine/zshmul/djinn.nvim/vigil change, no
  archive or removal of the old repos, no switch/test, no push.
