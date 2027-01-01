# M0 · Agree on the Prototype & Technical Spikes (`GW-001`–`GW-005`)

**Status:** In progress — all five baseline decisions locked (2026-12-31); `GW-001` and `GW-003` pass their headless tests
**Goal:** Retire the five highest-risk technical unknowns in isolated grey-box trials (`trials/gw-001/`–`gw-005/`) and lock engineering budgets before writing production code.
**Dependencies:** None
**Decisions:** [001 Engine & Physics](../decisions/001-engine-and-physics.md) · [002 Building & Parts](../decisions/002-building-and-parts.md) · [003 Quarry & Network](../decisions/003-quarry-and-network.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages Summary

| Work Package | Deliverable | Status | Pass Evidence |
| --- | --- | --- | --- |
| **`GW-001`** | Code-driven `12 m` lift + goblin + 3 crates | Headless pass on `main` (PR #2) | Close manual playtest checklist below: walk, sprint, jump, and board/alight moving deck at `0.2 m` and `12.2 m` without clipping or launching. |
| **`GW-002`** | Compound `Assembly` + Hinge & Winch/Ram + Obstruction + Mid-cycle Reload | Next | Same kit builds hinged drawbridge + loaded lift; 20 cycles each; obstacle triggers clean stall (`<= 2` ticks, no tunneling); reload resumes exact phase (`< 0.001 m` / `< 0.05°`) with zero cargo loss. |
| **`GW-003`** | Smooth SDF land in Rust, across several chunks, + Flatten/Grade + Anchor Contract + digging in co-op | Headless pass ([results](../../trials/gw-003/README.md)). Left: play it, and run it on the reference PC | Carve diagonal shelf + vertical shaft; chunk remesh + collision rebuild `<= 6.0 ms` main-thread (or async); digging under anchor triggers defined warning/pause; sparse delta save/reload is lossless. |
| **`GW-004`** | Headless + grey-box mass-conserving line (`WorldLedger`) | Planned | `Miner -> Hopper/Belt -> Crusher -> Smelter -> Chest` at Quarry Test rates; `total_ore_equivalents == 60` asserted every tick; power cut + reload + recovery passes; `>= 20 ingots` in `<= 300 s`. |
| **`GW-005`** | Listen-server co-op lift + edit conflict + reconnect | Planned | Host + 1–3 local clients ride moving lift; simultaneous stop-edit + start-lift resolves identically on all peers; per-assembly lock rejects concurrent edit; mid-cycle reconnect matches cargo recount. |
| **`M0.Docs`** | Three signed-off decision briefs in `docs/decisions/` | Added in this branch | `001`, `002`, and `003` merged to `main`. |

## M0 Exit Gate & Fallback Triggers

- **Exit Gate:** All five trials pass on the locked reference PC with recorded frame-time and memory metrics; all three decision briefs merged to `main`.
- **Fallback Triggers:**
  - If dynamic multi-body constraints jitter or exceed `4.0 ms` in `GW-002` → lock strictly to compound assemblies + parametric actuators.
  - If smooth SDF land in Rust misses `6.0 ms` in `GW-003`, or Flatten/Grade UX fails the gate → store it as **0.5 m blocks under the same smooth skin + player-built timber/stone ramps**.

---

## Technical Trial Specifications

All trials live under `trials/gw-00X/`, target **Godot 4.8 + Jolt + typed GDScript**, and expose an automated headless runner invoked with `godot --headless --fixed-fps 60 --path trials/gw-00X -- --<flag>`.

### `GW-001` · Freight Elevator Ride *(Existing — PR #2 Merged)*

**Already verified headless:**

```bash
godot --headless --fixed-fps 60 --path trials/gw-001 -- --lift-test
```

- 20 cycles (40 trips), `12.0 m` rise (`0.2 m` to `12.2 m`), `4 × 0.2 × 4 m` deck with `0.1 × 0.3 × 4 m` side lips, `2.0 m/s` max speed / `2.0 m/s²` accel, `1.3 m` goblin capsule (`0.3 m` radius, `1.15 m` eye height, `floor_snap_length = 0.3`), three `10 kg` `0.6 m` crates.
- Pass bounds: `highest_top > 12.19`, `max_player_gap < 0.15 m`, `max_crate_gap < 0.15 m`, `max_crate_drift < 0.25 m`.

**Remaining manual playtest checklist to close `GW-001`:**

1. Walk continuously around the deck while ascending and descending; verify no snagging, teleporting, or foot-slip.
2. Sprint and repeatedly **jump** on the moving deck during both acceleration upward and deceleration at `12.2 m`; verify the goblin stays aboard and lands cleanly without launching off-deck.
3. Board and alight at **both** the ground slab (`y = 0.0`) and the upper ledge (`y = 12.2`, `z = -4.05`) while stopping; verify zero lip snagging or gap fall-through.
4. Push a `10 kg` crate onto the deck edge and ride a cycle; confirm it rides securely behind the `0.3 m` side lips.
5. Record perceived motion comfort (camera jitter, frame pacing) on the reference PC.

---

### `GW-002` · Compound Assembly, Hinge/Winch Actuators, Obstruction & Reload *(Next Trial)*

**Purpose:** Prove that **one reusable compound `Assembly` + parametric `Actuator` architecture** builds both a hinged drawbridge and a loaded freight lift, detects obstructions cleanly without tunneling, performs Safe Reset, and survives exact mid-cycle save/reload.

**Proposed folder structure:**

```text
trials/gw-002/
  project.godot              # Godot 4.8, Jolt Physics
  main.tscn / main.gd        # Test yard: drawbridge pit + 12 m lift shaft + controls
  assembly.gd                # Compound AnimatableBody3D built from PartSpec list
  actuator.gd                # Parametric HINGE / WINCH / RAM controller + swept probe
  save_state.gd              # JSON save/load for parts, ActuatorState, loose crates
  gw002_test.gd              # Headless automated verification (--gw002-test)
```

**Core data contracts:**

- **`PartSpec`:** `{id: String, kind: String, local_pos: Vector3, local_rot: Vector3, size: Vector3, mass: float}`
- **`ActuatorState`:** `{id: String, kind: StringName, progress: float, target: float, velocity: float, min_stop: float, max_stop: float, status: StringName}`
  - `kind`: `&"hinge"`, `&"winch"`, `&"ram"`
  - `status`: `&"idle"`, `&"powered"`, `&"stalled"`, `&"blocked"`
- **Compound build rule:** Every `PartSpec` attached to an `Assembly` appends a `CollisionShape3D` and `MeshInstance3D` child to a **single** `AnimatableBody3D` (`sync_to_physics = true`).
- **Swept obstruction probe:** Before applying each physics-tick transform step, run `PhysicsServer3D.body_test_motion` (or `PhysicsShapeQueryParameters3D` sweep along the incremental displacement/rotation arc) ignoring the assembly itself and **riding cargo on top of a flat lift deck**. Any solid hit on the leading face transitions `status = &"blocked"`, zeroes `velocity`, and stops without overlapping the obstacle.

**Automated CLI run:**

```bash
godot --headless --fixed-fps 60 --path trials/gw-002 -- --gw002-test
```

**Pass / Fail assertions:**

| # | Check | Pass Threshold |
| --- | --- | --- |
| **1** | Drawbridge (`4 × 3 m` compound deck + 2 beams + hinge, `0°` ↔ `85°`) | Completes **20 full cycles**; final angles within `±0.05°` of stops |
| **2** | Freight Lift (`4 × 4 m` compound deck + side lips + back stop + winch, `0.2 m` ↔ `12.2 m`, three `10 kg` crates) | Completes **20 full cycles**; crate gap `< 0.15 m`; lateral drift `< 0.25 m` |
| **3** | Obstruction fault (fixed block placed at `y = 6.0 m` on lift path and at `45°` on bridge arc) | Both transition to `&"blocked"` within **`<= 2` physics ticks** of contact; penetration/tunneling **`< 0.02 m`**; crates stay intact |
| **4** | Safe Reset & recovery | Clearing obstacle + triggering `safe_reset` returns `&"idle"` / completes travel with zero cargo loss |
| **5** | Mid-cycle save/reload | Save JSON at `progress ≈ 0.52`, free scene, reload from JSON → position error **`< 0.001 m`**, hinge angle error **`< 0.05°`**, crate count exact (`3`), resumes cleanly to target stop |
| **6** | Performance | Combined physics step on reference PC **`<= 4.0 ms`** (record avg + p99 in PR notes) |

**Fallback trigger:** If `PhysicsShapeQueryParameters3D` rotational sweep misses thin obstacles on the hinge arc, test dual-step swept sub-stepping (2–4 sub-steps inside `_physics_process` when angular step exceeds threshold) before considering alternative collision proxies.

---

### `GW-003` · Smooth SDF Terrain, Flatten/Grade & Anchor Contract

**Updated 2027-01-01** for [Decision 004](../decisions/004-dig-anywhere.md): the land is no longer a bounded patch, and the quarry is built on the result.

**Purpose:** Prove that **smooth SDF land that can be dug anywhere** hits the `<= 6.0 ms` remesh+collision budget, feels good to carve **and** flatten for machine pads, cleanly enforces the anchor contract when dug underneath, and saves/reloads compactly.

**Scope & geometry:**

- Land: **`64 × 32 × 64 m`**, `0.5 m` voxel spacing, partitioned into `16³` chunks (`8 × 8 × 8 m` per chunk). That is a quarry-sized map with its `12 m` cliff made of the same land. Every part of it can be dug except its edges and bottom.
- Storing, digging and surfacing the land are in Rust. The collision is made from the same surface that is drawn.
- Brush tools: **Free Carve** (sphere subtract/add), **Flatten Pad** (plane-aligned cut/fill locked to initial hit height), **Grade Ramp** (angled plane locked to player-chosen pitch between two points).
- Crumb cleanup: connected-component flood fill removes isolated islands below `0.25 m³` volume and converts them to spoil counter.
- Anchor contract: one mounted lift frame with 4 auto-embedding support legs anchored in SDF rock.

**Automated CLI run:**

```bash
godot --headless --fixed-fps 60 --path trials/gw-003 -- --gw003-test
```

**Pass / Fail assertions:**

| # | Check | Pass Threshold |
| --- | --- | --- |
| **1** | Shape test | Scripted brushes carve a **`12 m` diagonal ramp** (`<= 30°` slope) and a **`4 × 4 × 12 m` vertical shaft**; goblin walks up ramp cleanly without jumping |
| **2** | Remesh + collision latency | Single-chunk rebuild (visual `ArrayMesh` + `ConcavePolygonShape3D`) **`<= 6.0 ms`** p95 main-thread (or async off main thread with zero main-thread hitch `> 6.0 ms`) |
| **3** | Anchor contract | Digging beneath 2 of 4 legs keeps assembly braced with warning flag; digging beneath **all 4 anchors** triggers defined state (`&"unanchored_paused"`, warning emitted, no NaN/explosion) |
| **4** | Crumb cleanup | Carving an undercut island below threshold removes floating geometry and increments `spoil_mined` deterministically |
| **5** | Sparse delta save/reload | Serialize only modified SDF cells/chunks → reload → SDF field hash matches bit-for-bit, file size recorded |
| **6** | Chunk borders | Dig across a corner where eight chunks meet → no gaps in the surface or the collision, and all changed chunks rebuild within the same limit as check 2 |
| **7** | Digging in co-op | Host and guest dig the same spot at once, and a third player joins afterwards → land hash matches on all three, bytes sent per dig recorded |
| **8** | Machines against land | A belt, a lift and a placed deck are each refused or stopped by smooth land as they are by boxes today |
| **9** | Far land | Draw `1 km` of land with simpler distant chunks on the reference PC → frame stays within `16.6 ms`, memory recorded |

**Fallback trigger:**
1. If a rebuild exceeds `6.0 ms` p95 → build the collision off the main thread, then try the coarser spacing in [Decision 004](../decisions/004-dig-anywhere.md).
2. If it **still** misses `6.0 ms`, **or** manual testers report building on Flatten/Grade pads feels slow/fiddly compared to contraption assembly → store `M3` land as **0.5 m blocks under the same smooth skin + player-built timber/stone ramps**.

---

### `GW-004` · Mass-Conserving Production Line (`WorldLedger`)

**Purpose:** Prove the canonical item-ownership and conservation engine (`WorldLedger`) under the exact [quarry-test.md](../quarry-test.md) rates and fault conditions — first headless, optionally visualized with grey-box boxes and slotted item markers.

**Fixture & rates:**

- Initial state: `deposit_raw = 60`, `smelter_charcoal = 30`, all buffers/transit/chest = `0`.
- `miner`: `12 ore/min` (`1` every `5.0 s`).
- `crusher`: `12 ore/min` (`1 raw -> 1 crushed` every `5.0 s`).
- `smelter`: `6 ingots/min` (`2 crushed + 1 charcoal -> 1 ingot` every `10.0 s`).
- **Topology A (Batch Lift):** Hopper → `4`-slot lift cage (`20 s` round trip) → Crusher → Smelter → Receiving Chest.
- **Topology B (Continuous Belt):** Slat belt (`12 s` transit) → Buffer → Crusher → Chute → Smelter → Receiving Chest.

**Automated CLI run:**

```bash
godot --headless --fixed-fps 60 --path trials/gw-004 -- --gw004-test
```

**Pass / Fail assertions:**

1. **Per-tick invariant (both topologies):** `total_ore_equivalents() == 60` on **every single physics tick** (including `reserved_recipe_inputs` mid-craft) and `charcoal_remaining + ingots_completed + charcoal_reserved == 30`.
2. **Throughput target:** Both Topology A and Topology B deliver **`>= 20 ingots` within `300 s`** (`<= 18,000` ticks at `60 Hz`).
3. **Fault run:** Cap receiving chest capacity at `5` → verify `&"blocked"` backpressure propagates upstream without dropping items → cut power mid-transit → save JSON → reload → restore power & uncap chest → automatic recovery completes with **exact `60 ore-equivalents`** and zero duplicate credits.
4. **Off-screen parity check (`M4` preview):** Analytical fast-forward tick matches live slotted simulation output within `±1` in-flight unit over `300 s` with exact conservation.

---

### `GW-005` · 4-Player-Ready Listen-Server Co-op Lift & Conflict Test

**Purpose:** De-risk `ENetMultiplayerPeer` authority, moving-deck interpolation, per-assembly edit locking, and mid-cycle reconnection on the `GW-001`/`GW-002` lift before `M1` hardcodes single-player assumptions.

**Topology:** 1 host (listen server running `WorldAuthority` + `WorldLedger`) + 1–3 headless client processes on `127.0.0.1` (`2P` interactive test + `4P` scripted soak).

**Run:** Launch 1 host (`--server --expected-clients 3`) + 3 clients (`--client`) locally via a runner script (`trials/gw-005/run_test.sh` or `.ps1`).

**Pass / Fail assertions:**

| # | Check | Pass Threshold |
| --- | --- | --- |
| **1** | 4 players riding moving `12 m` lift | Zero fall-through or ejection over `5` cycles across simulated `50 ms` RTT / `1%` jitter |
| **2** | Concurrent stop-edit + start-lift | Client A sends `set_stop(8.0)` while Client B sends `toggle_lift()` on the same tick → **all 4 peers converge** on identical target height and revision ID |
| **3** | Per-assembly soft edit lock | Client A acquires lock on Lift → Client B's edit command on Lift is cleanly **rejected** while Client B's edit on an adjacent Bench Assembly **succeeds** |
| **4** | Mid-cycle disconnect & reconnect | Client C disconnects at `height ≈ 6.0 m`, host completes delivery cycle, Client C reconnects → state hash (assembly transforms, `ActuatorState`, `WorldLedger` crate/ingot counts) matches host **bit-for-bit** |
