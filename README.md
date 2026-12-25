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

Phase 5 (pins and swap) is delivered: window pins `Alt+n` / `Alt+0..9`, swap `Alt+s`, session tree
on `Alt+Shift+S` (see "Pins and swap (Phase 5)").

## Layout

- `keys/` : the keymap table (`actions.nix`) and level ownership (`ownership.nix`).
- `layers/core` : master `programs.hyprmux.enable` option.
- `layers/nvim` : nvf-based Neovim builder, standalone package and HM module (`programs.hyprmux.nvim.*`), Lua helpers.
- `layers/tmux` : tmux conf renderer, standalone package and HM module (`programs.hyprmux.tmux.*`).
- `layers/kitty` : kitty config renderer.
- `layers/checks.nix`, `layers/golden-checks.nix`, `layers/*/checks.nix` : the gates.
- `tests/fixtures` : frozen golden outputs (nvim lua, tmux conf, clipboard scripts, kitty.nix, pinned revs).
- `scripts/` : `gen-golden.sh`, `guard.sh`, `drift-kitty.sh`, `repo04-hosts-check.sh`, `diff-lines.sh`
  (changed-line extractor used by the golden re-baselines and the hosts proof), `layer-runtime-tmux.sh`,
  `nav-runtime-tmux.sh` (manual runs of the runtime batteries).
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

## Hierarchical navigation and edge creation (Phase 4)

One Alt family at three levels. The tmux layer is the default owner of window and session
navigation; the nvim binds are the chain's inner step (tmux's root table intercepts first when
both are on, so the nvim window binds only act without tmux).

| Keys | tmux | nvim |
|---|---|---|
| `Alt+h/j/k/l` | pane focus (unchanged); nvim panes get the key forwarded via `@pane-is-vim` | split focus via smart-splits (unchanged); `at_edge = "stop"`, then the move is handed to tmux |
| `Alt+H` / `Alt+L` | previous / next window | previous / next tab page, no wrap |
| `Alt+J` / `Alt+K` | next / previous session (`switch-client`) | - |

The edge rule (no wrap anywhere): a press that is blocked at an edge (first/last window,
first/last session, a pane at the window border) shows a hint (`window edge: press M-L again
to create a window`, 1500 ms) and arms creation for that direction; a second press in the
same direction within ~1000 ms creates a terminal (a window before/after the current one, a
session the client switches to, or a split on that side), with the current pane's cwd. A
successful move, a press in the opposite direction or the expiry clears the arm. Created items
are always terminals (a shell), never an editor.

Dropped and deferred keys:

- The old `Alt+Shift+h/j/k/l` window 0-3 binds are gone; `Alt+H/L` and `Alt+J/K` replace them.
- The editor pane/window keys (`Alt+v` / `Alt+V`) are **deferred and not bound** in tmux or in
  nvim: they collide with Vigil's tmux binds (CREATE-03, revisited after the pins phase). The
  structural-action machinery from Phase 3 stays in place for them.

Tunables live in `keys/actions.nix`: `armMs` (arm expiry, 1000) and `hintMs` (hint display,
1500), next to the per-direction arm options and split commands.

Behaviour notes:

- Arm state is kept in tmux user options (`@hyprmux-arm-*`, set with `-g`), so it is
  **server-global**: every client and session of one tmux server shares it. That is fine for
  the single-user workflow; a second client pressing at its own edge within the window would
  see the first client's arm (it expires within a second).
- The expiry is a delayed `run-shell` that cannot be cancelled, so it is token-guarded: each arm
  stores a fresh value of the `@hyprmux-arm-seq` counter, and the expiry job only clears the arm
  if it still holds the value it was scheduled for. Arming, disarming and re-arming inside one
  second therefore keeps the new arm for its full window (a stale job clears nothing).
- The generated `run-shell` / `if-shell` children call bare `tmux`, `tail` and `head`, resolved
  through the **tmux server's environment**. Start the server with tmux and coreutils on PATH
  (true under the HM/NixOS-managed login environment). Without them the session edges and the
  arm expiry fail safe: nothing is created.
- On this host `tmux` on PATH is the tshmux wrapper (`exec tmux -f <live conf> "$@"`), and tmux
  3.8 loads every `-f` file, so a throwaway server started through it also loads the live conf
  (plugin loaders, Vigil binds). `scripts/nav-runtime-tmux.sh` refuses wrapper scripts: pass
  `HYPRMUX_TMUX=<real tmux binary>` for a manual run. `scripts/layer-runtime-tmux.sh` has the
  same guard since phase 5.

The proofs are the `nav-runtime-tmux` / `tmux-structural-runtime` / `nvim-structural-runtime`
flake checks (throwaway `tmux -L` servers driven like a user: pty client, `send-keys -K`),
the golden fixtures with their `tests/fixtures/expected-diff-*.txt` sidecars (the exact line
lists phase 4 changed), and the hosts proof below.

## Pins and swap (Phase 5)

Numbered slots for windows, plus an exchange of two pinned windows. The tmux layer owns these
by default.

| Keys | tmux | nvim |
|---|---|---|
| `Alt+n` then `0-9` | pin the current window to that slot | - |
| `Alt+0` .. `Alt+9` | jump to the slot's window (any window or session; the client switches) | - |
| `Alt+s` then two slot keys | exchange the places of the two pinned windows (same or different sessions) | - |
| `Alt+Shift+S` | session tree (moved from `Alt+s`) | - |

The nvim column is `-`: an nvim-without-tmux fallback is NVIM-01 (v2).

Semantics: the pin unit is the tmux WINDOW. A multi-pane window is pinned as a whole, jumped to
on its active pane and swapped with all its panes. Slots live in server-global user options
`@hyprmux-pin-<slot>` holding the window id (unique per server, follows renames and moves).
One window per slot; a window may hold several slots; pinning a taken slot replaces it. Jumping
to an empty or dead slot shows "pin: slot N is empty" and moves nothing. Swap needs two
different live pinned slots, else a hint and no change. Swap uses `swap-window` WITHOUT `-d`:
each session keeps its current index, so if you are looking at one of the two swapped windows
you now see the other one at that position (pins keep following the window ids).

Capture: after `Alt+n` / `Alt+s` a short key table is active (hint shown, `prefixMs` = 2000 ms).
Escape, any non-slot key (including root keys such as `Alt+h`) or the timeout cancels it and the
key is swallowed (nothing reaches the shell or nvim). After the last slot key nothing stays armed.

Closed targets: killing a pinned window, closing its last pane or killing its session clears the
slot automatically through one indexed hook `window-unlinked[77]` (idempotent on config reload)
plus a prune at the start of pin/swap. Moving a window to another session keeps its pin. Known
limit: after a tmux-resurrect / continuum restore every window id changes, so all pins read as
dead and are dropped.

Reassignments:

- `Alt+n` (new window) is now pin and `Alt+s` (session tree) is now swap. There is no explicit
  "new terminal window" key any more: use the phase-4 edge double-press (`Alt+L` at the last
  window twice).
- `Alt+Shift+S` opens the session tree. `Alt+Shift+N` (new session), `Alt+Shift+X` (kill
  session), `Alt+d`, `Alt+q`, `Alt+:` are unchanged.
- `Alt+v` / `Alt+V` stay unbound (Vigil collision).
- `Alt+-` and `Alt+_` (the old side-by-side / stacked split binds) are unbound; use the edge
  double-press at a pane border to split.

Tunables live on the `pin` action in `keys/actions.nix`: `prefixMs` (capture timeout, 2000),
`hintMs` (1500), `cancelMs` (1000), `slots`, the hint texts and the hook index (77). The three
actions are `class = "structural"` with `optionalOwner = true`, so tmux owns them by default and
a config without a tmux layer builds with no pin rows; when Phase 6 enables Hyprland the tmux
binds become guarded automatically.

Behaviour notes:

- Capture and swap state are server-global options (`@hyprmux-cap`, `@hyprmux-swap-a/b`): two
  clients capturing at the same moment share them (single-user trade-off; ids are re-validated
  before use). Multi-client capture is unsupported: if a second client enters a capture, the first
  client's timeout no-ops and it stays in its capture table until its next key (which cancels it).
  The timeout only ever resets a client that is still in a `hyprmux-*` key table, so a stale job
  never disturbs a prefix or other table you typed after a finished capture.
- The expiry job calls bare `tmux` from the server environment (same PATH assumption as phase 4,
  shared with the arm job in `layers/tmux/_arm.nix`). Without a tmux on PATH, or with one whose
  protocol does not match the running server (e.g. after a NixOS upgrade with the old server still
  up), the job fails silently (`2>/dev/null`) and the capture never times out, but any key still
  cancels it. A PATH-less server may also leave a view-mode on the pane; press `q`/Escape to leave
  it. Restart the tmux server after upgrading tmux.
- Mouse events during a capture cancel it (manual check, not in the battery).
- A tmux-resurrect restore drops all pins (new window ids); re-pin after restoring.
- The throwaway-server harness refuses the tshmux wrapper: use `HYPRMUX_TMUX=<real tmux binary>`
  for manual runs of `scripts/pin-runtime-tmux.sh`, `scripts/nav-runtime-tmux.sh` and
  `scripts/layer-runtime-tmux.sh` (the last one now has the same guard).
- Cleanup (later, D15): the remaining literal template binds (`M-N`, `M-X`, `M-d`,
  `M-q`, `M-:`, `M-S`) are to be moved into the table.

The proofs are the flake checks `tmux-pin-render`, `tmux-listkeys`, `tmux-no-duplicate-binds`,
`pin-runtime-tmux` and `pin-runtime-tmux-hm`, the golden sidecars
`tests/fixtures/expected-diff-05-*-{tmux,cheatsheet}.txt`, and the hosts proof (which covers the
phase-5 lines).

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

vigil only injects into `programs.tshmux.extraConfig` while tshmux is enabled, and tshmux turns
`programs."vigil-tmux".enable` off with itself (mkDefault). So with tshmux off, hyprmux takes over that
cascade: `vigil-tmux.enable` follows `programs.tshmux.vigil.enable` (an explicit user value still wins)
and vigil's `run-shell` line is appended to the hyprmux tmux config, where tshmux put it. Check:
`tmux-vigil-takeover`. spine's `modules/hyprmux.nix` applies this transition config when a host sets
`programs.hyprmux.enable = true`.

## REPO-04: hosts consumes hyprmux (without modifying hosts)

`scripts/repo04-hosts-check.sh eval|build` creates a scratch flake in
`${HYPRMUX_SCRATCH}/hosts-check` that takes `hosts` and `hyprmux` via `path:` inputs
(`hyprmux.inputs.nixpkgs.follows = "hosts/nixpkgs"`) and defines `baseline`
(= `hosts.nixosConfigurations.nixos`), `off` (`programs.hyprmux.enable = false`) and `on` (hyprmux
nvim/tmux enabled with every option explicitly mirrored from shmulvim/tshmux, extraConfig NOT copied,
old tshmux disabled, shmulvim installPackage off). It refreshes the scratch lock's `path:` nodes
(hosts and hyprmux) on every run; the GitHub inputs stay pinned by hosts' own `flake.lock`.

What it proves:

- `eval`: the baseline toplevel drvPath == the `off` drvPath (hyprmux disabled is a no-op), and the
  `on` output differs from `baseline` **only in the intended lines**: the normalized (store paths
  masked by `tests/fixtures/normalize.pl`) `.tmux.conf` and `nvf-print-config` init are compared with
  `scripts/diff-lines.sh`, and the +/- line list must equal, as a multiset, the persisted expected
  list (`tests/fixtures/expected-diff-04-01-tmux.txt` for tmux; the union of
  `tests/fixtures/expected-diff-*-nvim.txt` for nvim). Nothing is retyped in the script. Any other
  differing line fails the proof (a finding, never whitelisted). Before the verdict is trusted a
  positive control asserts on every run that the gate rejects a bogus expected line, a bogus observed
  line and a dropped expected line. `guard.sh check` shows hosts, spine, zshmul, djinn.nvim, vigil
  unchanged.
- `build`: `nixos-rebuild build --flake path:<scratch>#{off,on} --no-link` (no sudo; fallback
  `nix build ...toplevel --no-link`); build only.

Until Phase 3 the proof was byte equality (2026-12-17: the `.tmux.conf` and `nvf-with-helpers`
outPaths of `on` were identical to baseline, so the bridged djinn and vigil extraConfig reproduced
the output byte for byte). Phase 4 changes the output on purpose (nav block + armed focus block,
slot binds dropped, smart-splits `at_edge` at the top level), hence the expected-diff form.

Result (2026-12-21): `eval` green in 388 s (three runs) - baseline == `off`; tmux 20 observed
lines == 20 expected, nvim 34 observed == 34 expected (32 windowNav + 2 `at_edge`), positive
controls rejected all three corruptions for both families. `build` green in 167 s
(`nixos-rebuild build` for `off` and `on`). Run against hosts `HEAD` at the time (`141003c`,
exported read-only with `git archive` into the scratch dir, `HYPRMUX_HOSTS=<export>`): the hosts
**working tree** did not evaluate at all that day (an in-progress `shmulcode...gsdGateExempt`
option not yet in the locked spine), with or without hyprmux - not this repo's doing; re-run the
script on the working tree once hosts evaluates again.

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
