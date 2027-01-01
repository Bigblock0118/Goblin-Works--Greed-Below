# Decision 001 — Engine, Physics Model, Terrain & Performance Budgets

**Decision date:** 2026-12-31
**Status:** Locked for `M0`–`M1` (re-evaluated only if a trial fails its exit gate)
**Related:** [ROADMAP](../../ROADMAP.md) · [M0 Spikes & Trials](../roadmap/m0-spikes.md) · [GW-001 Trial](../../trials/gw-001/)

---

## 1. Engine & Language Stack

- **Locked:** **Godot 4.8 stable**, built-in **Jolt Physics** (`3d/physics_engine="Jolt Physics"`), **typed GDScript** for all gameplay systems, building tools, UI, networking commands, and headless tests.
- **Escape hatch:** **C#** or a small **C++/Rust GDExtension** is permitted **only** when a measured spike fails a locked frame-time budget (prime candidates: smooth SDF meshing in `GW-003`, high-volume factory ticks in `M7`).
- **Why not Unreal 5 / Unity / Bevy:**
  - **Unreal 5** lacks native overhang/cave terrain (requiring third-party voxel plugins), introduces heavy binary `.uasset` merge friction, and slows headless CI.
  - **Unity** adds commercial seat thresholds above its free tier and PhysX fighting on moving decks carrying loose cargo.
  - **Bevy** lacks a mature 3D editor and UI workflow, slowing small-team iteration on construction tools.
  - **Godot 4.8** (MIT) ships built-in Jolt Physics and fast `--headless --fixed-fps 60` CLI tests, directly fitting contraption physics and regression CI (already proven in [`trials/gw-001/`](../../trials/gw-001/)).

## 2. Physics Architecture: Compound Assemblies + Controlled Actuators

- **Rule:** Never assemble multi-part player contraptions out of long chains of free dynamic `RigidBody3D` bodies connected by physics joints.
- **Compound `Assembly`:** Rigidly connected beams, decks, brackets, walls, and hoppers merge into **one physics body** owning multiple `CollisionShape3D` children (static when anchored, `AnimatableBody3D` with `sync_to_physics = true` when driven by an actuator).
- **Controlled `Actuator`:** Hinges, winches, screw drives, and hydraulic rams advance along deterministic, parametric motion profiles (extending [`trials/gw-001/elevator.gd`](../../trials/gw-001/elevator.gd)), coupled to power/torque limits and swept obstruction detection.
- **Reserved dynamic bodies:** Full `RigidBody3D` simulation is reserved for intentionally loose cargo/crates and `M6` wheeled vehicle chassis.

## 3. Terrain Representation: Option A — Smooth SDF Deformable Terrain

- **Locked:** **Smooth SDF terrain** (Marching Cubes / Transvoxel class) inside **bounded editable regions** (quarry and selected basins first).
- **Mandatory Day-1 usability companions** *(preventing bumpy-terrain building frustration)*:
  1. **Dual digging mode:** *Free Carve* (organic mining/tunnels) **and** *Flatten / Grade* (lock onto a starting point or target slope angle to shave dead-flat smelter pads and smooth diagonal hauler ramps).
  2. **Auto-embedding foundations:** Support legs, anchor pads, and mounts automatically extend down to meet uneven rock surfaces; rails and belts permit configurable minor rock overlap rather than failing on every bump.
  3. **Floating-crumb cleanup:** Disconnected micro-islands below a minimum SDF volume threshold automatically break into mined spoil/stone so caves stay clean.
- **Explicit fallback (`GW-003` gate):** If pure GDScript SDF meshing misses `6.0 ms` main-thread (try a focused C# or GDExtension mesher first) or if manual build testing finds Smooth SDF frustrating even with Flatten/Grade, pivot to **0.5 m sub-block voxel terrain + player-built timber/stone ramps**.

## 4. Reference Hardware & Frame-Time Budgets

- **Reference PC:** Mid-range desktop — 6-core CPU, 16 GB RAM, RTX 2060 / RX 5600 XT 6 GB GPU class.
- **Target framerate:** **60 FPS** at 1080p–1440p (`16.6 ms` total frame budget).
- **Hard spike caps:**

| Subsystem | Hard Budget | Measurement Point |
| --- | --- | --- |
| Physics + Jolt step | **`<= 4.0 ms`** | Busy `M3` quarry (active lift/ramp + machines + loose crates) |
| Terrain chunk remesh + collision rebuild | **`<= 6.0 ms`** main-thread *(or async off main thread)* | Single `16³` SDF chunk carve/flatten in `GW-003` |
| Blueprint stamp | **`<= 8.0 ms`** | Stamping a multi-part quarry assembly in `M5` |
