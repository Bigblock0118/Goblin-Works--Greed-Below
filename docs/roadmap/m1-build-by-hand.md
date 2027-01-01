# M1 · Build by Hand (The Free-Build Yard)

**Status:** Planned
**Goal:** Stand up the production codebase and make freeform building feel fast, precise, tactile, and mistake-forgiving — fun even with unlimited materials.
**Dependencies:** [M0 exit gate](m0-spikes.md) passed
**Decisions:** [001 Engine & Physics](../decisions/001-engine-and-physics.md) · [002 Building & Parts](../decisions/002-building-and-parts.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages

- **`M1.1` Production Skeleton & `WorldAuthority`:** Create main Godot 4.8 project (retaining `trials/` as historical reference or migrating checks to `tests/`). Implement `WorldAuthority`, serializable `BuildCommand`, multi-step Undo/Redo command stack, and versioned save format (`save_version = 1` with atomic write + backup).
- **`M1.2` Goblin Controller & Free-Build Yard:** Refine `1.3 m` first-person goblin controller (camera eye `1.15 m`, responsive stepping/boarding, crouching, sprint, placeholder green first-person hands, raycast builder tool). Build a clean yard with a `12 m` cliff wall, chasm bridge gap, flat pad, and measuring grid.
- **`M1.3` Parametric Core Structural Kit:**
  - **Beams** (stretchable length, wood/stone/iron variants)
  - **Decks / Platforms** (resizable width × length, toggleable side guard lips)
  - **Supports, Brackets & Auto-Embedding Ground Anchors** (extend cleanly into uneven SDF rock)
  - **Storage Crates & Mounting Frames**
  - Automatic compilation into compound `Assembly` bodies with live structural graph connectivity.
- **`M1.4` Precision Building UX:**
  - Free placement + toggleable grid/surface/angle snapping (`15°` / `45°` / `90°` presets + free mode)
  - Local-axis offset nudge and rotation gizmos
  - Live **pre-commit validation:** highlights invalid connections, rock/part collisions, and *"removing this support leaves X parts unanchored"* warnings **before** committing
  - Multi-part selection grouping (move, rotate, duplicate, delete).
- **`M1.5` Save/Load & Yard Regression Test:** Headless round-trip check verifying exact transforms, joint metadata, connectivity graph, part counts, and undo/redo integrity after save/reload.

## Exit Gate

Two testers given the empty yard build noticeably distinct multi-level platforms and bridges; moving mounts, swapping materials, and removing loaded supports display accurate pre-commit warnings; undo and reload preserve the exact last valid assembly.

## Fallback Trigger

If arbitrary-angle free snapping makes joint connectivity validation brittle, default placement to modular attachment faces + `15°`/`45°` angle snaps while keeping free offset nudging.

## Regression Test Added

`test_build_save_undo.gd` — builds, resizes, groups, undoes/redoes, saves, and reloads, asserting exact transforms, connectivity, and part counts.
