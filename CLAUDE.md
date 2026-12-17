<!-- GSD:project-start source:PROJECT.md -->
## Project

**Hyprmux (placeholder name)**

One dendritic flake-parts repo (import-tree) that replaces the separate `shmulvim`, `tshmux` and Hyprland configs. A single keymap table (actions, keys, levels) is rendered into stacked layers (nvim < tmux < Hyprland, plus kitty), so panes, windows and sessions are navigated and created with the same keys at every layer. Each layer has an enable flag; the outermost enabled layer owns structural actions (create / pin / swap), while navigation is a chain that passes outward at each edge. For one user (shmul95) on NixOS, who lives in tmux + nvim and is moving toward Hyprland.

"Hyprmux" is a temporary name; rename before first public release.

**Core Value:** One keymap, one mental model across nvim, tmux and Hyprland: the same Alt keys move and create things at every layer, and turning a layer off (e.g. a headless host without Hyprland) hands its keys to the next layer instead of leaving gaps.

### Constraints

- **Tech stack**: Nix flakes, flake-parts + import-tree (dendritic), nvf for nvim, home-manager — matches the rest of the user's fleet (spine)
- **No behaviour change in the first refactor**: generated configs must be byte-identical to current ones before anything new is added — safety net for the migration
- **Compatibility**: must keep working on headless / remote hosts without a display (tmux + nvim layers only) and without home-manager (standalone packages)
- **Compatibility**: Vigil's tmux and kitty interfaces must not break until Hyprland replaces the kitty focus call
- **Dependencies**: smart-splits.nvim v3 core ships no multiplexer support; the `backend-tmux` plugin is pinned separately; nvf's `lazy.enable` means the smart-splits plugin must load at startup so tmux learns nvim owns the pane
- **Safety**: system switch needs sudo and is run by the user (`nixos-rebuild test` first); no pushes of the `hosts` repo without confirmation
<!-- GSD:project-end -->

<!-- GSD:stack-start source:STACK.md -->
## Technology Stack

Technology stack not yet documented. Will populate after codebase mapping or first phase.
<!-- GSD:stack-end -->

<!-- GSD:conventions-start source:CONVENTIONS.md -->
## Conventions

Conventions not yet established. Will populate as patterns emerge during development.
<!-- GSD:conventions-end -->

<!-- GSD:architecture-start source:ARCHITECTURE.md -->
## Architecture

Architecture not yet mapped. Follow existing patterns found in the codebase.
<!-- GSD:architecture-end -->

<!-- GSD:skills-start source:skills/ -->
## Project Skills

No project skills found. Add skills to any of: `.claude/skills/`, `.agents/skills/`, `.cursor/skills/`, `.github/skills/`, or `.codex/skills/` with a `SKILL.md` index file.
<!-- GSD:skills-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd-quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd-debug` for investigation and bug fixing
- `/gsd-execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->



<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd-profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->
