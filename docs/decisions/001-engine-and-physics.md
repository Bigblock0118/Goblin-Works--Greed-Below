# Decision 001 — Engine, Physics Model, Terrain & Performance Budgets

**Decision date:** 2026-12-31 · **Updated:** 2027-01-01, the factory rules move to Rust and digging is allowed anywhere
**Status:** Locked for `M0`–`M1` (re-evaluated only if a trial fails its exit gate)
**Related:** [ROADMAP](../../ROADMAP.md) · [M0 Spikes & Trials](../roadmap/m0-spikes.md) · [GW-001 Trial](../../trials/gw-001/)

---

## 1. Engine & Language Stack

- **Locked:** **Godot 4.8 stable**, built-in **Jolt Physics** (`3d/physics_engine="Jolt Physics"`), **Rust** for the factory rules, and **typed GDScript** for everything else: building tools, drawing, UI, networking, saving to disk, and headless tests.
- **The factory rules in Rust** ([`factory/`](../../factory/)) cover machines, power, belts, lifts, collisions, digging, blueprints, undo and every player command. They run inside Godot as a GDExtension. The rules contain no Godot code, so they can be tested without the engine.
- **Anything more than that:** **Rust**, **C#** or **C++** is permitted **only** when a measured spike fails a locked frame-time budget (prime candidate: smooth SDF meshing in `GW-003`; [Decision 004](004-dig-anywhere.md) proposes Rust for it).
- **Why not Unreal 5 / Unity / Bevy:**
  - **Unreal 5** lacks native overhang/cave terrain (requiring third-party voxel plugins), introduces heavy binary `.uasset` merge friction, and slows headless CI.
  - **Unity** adds commercial seat thresholds above its free tier and PhysX fighting on moving decks carrying loose cargo.
  - **Bevy** lacks a mature 3D editor and UI workflow, slowing small-team iteration on construction tools. It was tested against Godot on 2027-01-01, see below.
  - **Godot 4.8** (MIT) ships built-in Jolt Physics and fast `--headless --fixed-fps 60` CLI tests, directly fitting contraption physics and regression CI (already proven in [`trials/gw-001/`](../../trials/gw-001/)).

### Why the factory moved to Rust (2027-01-01)

The `M1`–`M5` prototype fell behind at about 50 machines. Most of the time went on searching: every machine looked through every part, 60 times a second. One step of the prototype's own rules in a factory of 1,000 machines and 500 other parts:

| Version | One step |
| --- | --- |
| Original GDScript rules | 2,643 ms |
| The same GDScript, with its searches remembered | 17.7 ms |
| Rust, called from Godot | **0.035 ms** |

The whole frame has `16.6 ms`, so fixing the GDScript alone would have left no time for anything else. 1,000 machines is a guess at a big co-op save, not a target.

**Bevy is not being used.** Godot runs the same Rust rules, so changing engine would not make the factory faster in practice. In a trial of both:

| Test | Godot | Bevy 0.20 |
| --- | --- | --- |
| Physics: 125 lifts carrying 500 loose crates (budget `4.0 ms`) | **1.1 ms** (Jolt) | 6.3 ms (Avian) |
| Moving 20,000 boxes, before drawing | 4.1 ms (one `MultiMesh`) | **1.5 ms** |

Moving to Bevy would also mean rebuilding the building tools, digging, blueprints and co-op that the prototype already has. Look at it again if the design needs tens of thousands of parts moving on screen at once. The Rust rules could move with it.

These times come from a 4-core cloud server without a graphics card, so compare them with each other. They are not reference PC results, and drawing was not measured.

## 2. Physics Architecture: Compound Assemblies + Controlled Actuators

- **Rule:** Never assemble multi-part player contraptions out of long chains of free dynamic `RigidBody3D` bodies connected by physics joints.
- **Compound `Assembly`:** Rigidly connected beams, decks, brackets, walls, and hoppers merge into **one physics body** owning multiple `CollisionShape3D` children (static when anchored, `AnimatableBody3D` with `sync_to_physics = true` when driven by an actuator).
- **Controlled `Actuator`:** Hinges, winches, screw drives, and hydraulic rams advance along deterministic, parametric motion profiles (extending [`trials/gw-001/elevator.gd`](../../trials/gw-001/elevator.gd)), coupled to power/torque limits and swept obstruction detection.
- **Reserved dynamic bodies:** Full `RigidBody3D` simulation is reserved for intentionally loose cargo/crates. This rule first included `M6` wheeled vehicle chassis. Haulers are driven actuators instead ([`haul.rs`](../../factory/rules/src/haul.rs)), because exact cargo counts, saves and co-op need the same motion everywhere.

## 3. Terrain Representation: Option A — Smooth SDF Deformable Terrain

- **Locked:** **Smooth SDF terrain** (Marching Cubes / Transvoxel class) **anywhere in the world**. This section first limited it to bounded regions. [Decision 004](004-dig-anywhere.md) has the change, its cost and the method.
- **Mandatory Day-1 usability companions** *(preventing bumpy-terrain building frustration)*:
  1. **Dual digging mode:** *Free Carve* (organic mining/tunnels) **and** *Flatten / Grade* (lock onto a starting point or target slope angle to shave dead-flat smelter pads and smooth diagonal hauler ramps).
  2. **Auto-embedding foundations:** Support legs, anchor pads, and mounts automatically extend down to meet uneven rock surfaces; rails and belts permit configurable minor rock overlap rather than failing on every bump.
  3. **Floating-crumb cleanup:** Disconnected micro-islands below a minimum SDF volume threshold automatically break into mined spoil/stone so caves stay clean.
- **Explicit fallback (`GW-003` gate):** If smooth SDF land misses its budget even in Rust, or manual build testing finds it frustrating even with Flatten/Grade, store the land as **0.5 m blocks under the same smooth skin**, with player-built timber and stone ramps.

## 4. Reference Hardware & Frame-Time Budgets

- **Reference PC:** Mid-range desktop — 6-core CPU, 16 GB RAM, RTX 2060 / RX 5600 XT 6 GB GPU class.
- **Target framerate:** **60 FPS** at 1080p–1440p (`16.6 ms` total frame budget).
- **Hard spike caps:**

| Subsystem | Hard Budget | Measurement Point |
| --- | --- | --- |
| Physics + Jolt step | **`<= 4.0 ms`** | Busy `M3` quarry (active lift/ramp + machines + loose crates) |
| Terrain chunk remesh + collision rebuild | **`<= 6.0 ms`** main-thread *(or async off main thread)* | Single `16³` SDF chunk carve/flatten in `GW-003` |
| Blueprint stamp | **`<= 8.0 ms`** | Stamping a multi-part quarry assembly in `M5` |
