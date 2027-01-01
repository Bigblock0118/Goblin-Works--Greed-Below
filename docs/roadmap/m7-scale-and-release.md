# M7 · Scale, Polish & Release Readiness

**Status:** Planned
**Goal:** Harden performance, save compatibility, accessibility, and multi-hour solo/4P co-op reliability for launch.
**Dependencies:** [M5](m5-progression-and-blueprints.md), [M5b](m5b-something-lurks-below.md) and [M6](m6-vehicles-and-docking.md) exit gates passed
**Decisions:** [001 Engine & Physics](../decisions/001-engine-and-physics.md) · [002 Building & Parts](../decisions/002-building-and-parts.md) · [003 Quarry & Network](../decisions/003-quarry-and-network.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages

- **`M7.1` Busy-Factory Profiling & Optimization:** Benchmark multi-region factories against locked M0 budgets (`16.6 ms` frame, `<= 4.0 ms` physics, `<= 6.0 ms` remesh, `<= 8.0 ms` stamp). Apply `MultiMesh` instancing, LOD tiers, pooled audio voices, and tuned off-screen simulation intervals (moving any proven hot loop to C# or GDExtension).
- **`M7.2` Save Safety & Migration:** Schema migration pipeline across saved versions, atomic temp-write + rolling backup rotation, crash-recovery checks, and safe handling for blueprints referencing deprecated/modified parts.
- **`M7.3` Accessibility, Controls & Polish:** Full keybinding, controller support evaluation, motion-stabilization/comfort toggle while riding moving lifts/vehicles, shape/icon/audio redundancy for every status state, full medieval-goblin soundscape, lighting, and VFX polish.
- **`M7.4` Independent Solo & 4P Co-op Trials:** Blind multi-hour solo and 4-player playtests. Zero P0 defects (data loss, softlocks, reproducible desyncs, crashes). Formal **Release / Retest / Scope-Cut** sign-off.

## Exit Gate

All agreed frame-time, memory, conservation, and 4P stability metrics met on the reference PC; zero open P0 defects; signed readiness decision recorded.
