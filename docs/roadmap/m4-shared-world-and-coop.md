# M4 · Prove a Shared World (Streaming, Off-Screen Sim & 4-Player Co-op)

**Status:** Planned
**Goal:** Scale from one bounded quarry to a persistent, streamed, 4-player cooperative world **before** multiplying content and biomes.
**Dependencies:** [M3 exit gate](m3-quarry-vertical-slice.md) passed
**Decisions:** [001 Engine & Physics](../decisions/001-engine-and-physics.md) · [003 Quarry & Network](../decisions/003-quarry-and-network.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages

- **`M4.1` Chunk Streaming & Persistent Terrain/Assemblies:**
  - Stream sparse SDF terrain deltas, anchored assemblies, and moving mechanisms by region distance.
  - Explicit border rules for structures, belts, and lifts spanning chunk boundaries (single owner-chunk + border-pinning contract so parts never duplicate or tear at seams).
- **`M4.2` Off-Screen Factory Simulation:**
  - Unloaded machine networks execute deterministic rate/event ticks on the exact same `WorldLedger` and recipe definitions as live machines.
  - Seamless handoff back to visual/kinematic animation when a player returns — no stall artifacts, no burst duplication.
- **`M4.3` 4-Player Listen-Server Co-op:**
  - Host runs authoritative `WorldAuthority` and `WorldLedger`; up to 3 remote clients send serialized `BuildCommand` / `ControlCommand` requests via `ENetMultiplayerPeer`.
  - Host broadcasts accepted deltas + interpolated actuator phases (keeping terrain sync packets compact via sparse SDF delta chunks).
  - **Contested-edit safety:** Soft-lock **only** the assembly actively being edited and display the teammate's ownership indicator (name/color/icon); never freeze unrelated building.
- **`M4.4` Join-in-Progress, Reconnect & Desync Test Suite:**
  - Full state snapshot sync on join/reconnect; checksum verification across terrain delta hash, actuator phases, and `WorldLedger` totals.
  - Automated multi-instance test simulating simultaneous stop-edit + lift-start and mid-cycle disconnect/rejoin.

## Exit Gate

In a multi-player quarry test (2P minimum live + 4P scripted load): carve SDF terrain across a chunk border beneath a loaded lift, leave and re-enter streaming range, perform competing edits on a shared mechanism, disconnect and reconnect mid-cycle, then save and reload — all peers agree on **one terrain state, one machine state, and exact conserved cargo**.

## Fallback Trigger

If streaming active moving mechanisms across arbitrary chunk borders proves unstable, keep active factories pinned inside slightly larger bounded editable basins connected by dedicated transport corridors, and simulate off-screen basins purely analytically.

## Regression Test Added

`test_stream_and_coop.gd` *(evolves `GW-005`)* — chunk unload/reload + 4P command authority conflict + mid-cycle reconnect → zero desync or loss.
