# Development roadmap

**Planning status.** Baseline decisions `M0` are locked (2026-12-31). Core foundation systems are now **implemented on `main`** (smooth SDF excavation in `factory-land`, 30-part mechanical/logistics/lighting kit in `factory-rules`, data-driven resource/recipe registry in `recipes.rs`, 5-step gated tutorial + Camp Workbench + Free-Build Sandbox separation, rolling `.bak` saves with session/slot persistence, compact co-op delta sync with per-player undo and 3 s assembly soft locks, and GitHub Actions Rust CI). Official milestone exit gates remain in progress pending live solo and two-player playtests.

## Immediate Target: Goblinworks 0.1 – The Quarry

**The quarry with a friend.** A player starts with basic tools, escapes the opening mine, gathers materials, unlocks machinery at the Camp Workbench, designs their own automated factory, and delivers 20 iron ingots to the upper quarry chest with a friend.

Current phase order:

1. **Phase 1 — Stabilize the foundation** *(in progress on `main`)*: progression & conservation accounting, Campaign vs. Free-Build Sandbox separation, save/load & co-op delta reliability, construction warnings, and automated CI.
2. **Phase 2 — Complete playable Quarry 0.1**: polish the opening tutorial, verify lift/ramp/chute-relay routes, and run solo + two-player playtests.
3. **Phase 3 — Expand construction & visual tiers**: primitive timber/rope → wrought iron/copper mechanical industry → reinforced arcane industry, plus modular machinery and item previews.
4. **Phase 4 — Connected `1,024 × 1,024 m` world**: continuous terrain streaming, multi-region resource chains (Flooded Marsh, Mountain Seam, Fungal Cavern, Ruined Workshop), and expanded Tiers 2–5 recipes.
5. **Phase 5 — Advanced engineering**: player-built vehicles, rails, underground creatures, and automated defenses.

## Locked baseline decisions

| # | Area | Decision | Details |
| --- | --- | --- | --- |
| **1** | **Engine & stack** | **Godot 4.8 stable + built-in Jolt Physics. Factory rules in Rust, everything else in typed GDScript** (updated 2027-01-01; more native code only for measured hot loops). | [Decision 001](docs/decisions/001-engine-and-physics.md) |
| **2** | **Terrain representation** | **Smooth SDF terrain that can be dug anywhere in the world** (updated 2027-01-01), with *Flatten/Grade*, auto-embedding legs, and crumb cleanup. | [Decision 004](docs/decisions/004-dig-anywhere.md) |
| **3** | **Budget cut priority** | **Shrink how far and how finely land is detailed first** (updated 2027-01-01), then creature numbers, then world size. Protect digging anywhere, freeform moving assemblies and host-authoritative co-op. | [Decision 004](docs/decisions/004-dig-anywhere.md) |
| **4** | **Multiplayer target** | **4-player co-op**, host-authoritative listen server (`ENetMultiplayerPeer` + per-assembly soft edit locks). | [Decision 003](docs/decisions/003-quarry-and-network.md) |
| **5** | **Reference PC & budgets** | 6-core CPU, 16 GB RAM, RTX 2060 / RX 5600 XT 6 GB class, **60 FPS** at 1080p–1440p (`16.6 ms`); physics **`<= 4.0 ms`**, terrain remesh **`<= 6.0 ms`**, blueprint stamp **`<= 8.0 ms`**. | [Decision 001](docs/decisions/001-engine-and-physics.md) |

## Milestone dependency map

```mermaid
flowchart TD
    M0["M0: Technical Spikes (GW-001..GW-005)"]
    M1["M1: Build by Hand (Yard, Authority, Save/Undo)"]
    M2["M2: Make It Move (Actuators, Power, Controls)"]
    M3["M3: The Quarry with a Friend (First Complete Game)"]
    M4["M4: Dig Anywhere, Together (Streaming, Off-Screen Sim, 4P Co-op)"]
    M5["M5: Expansion Loop (Blueprints, Processors, Tiers 2-5)"]
    M5B["M5b: Something Lurks Below (Creatures, Defenses, Combat)"]
    M6["M6: Factory on Wheels (Vehicles, Docking, Experiment Gate)"]
    M7["M7: Scale, Polish and Release Readiness"]

    M0 --> M1
    M1 --> M2
    M2 --> M3
    M3 --> M4
    M4 --> M5
    M4 --> M5B
    M4 --> M6
    M5 --> M7
    M5B --> M7
    M6 --> M7
```

*Note:* `M5`, `M5b` and `M6` can overlap once `M4` locks chunk streaming and 4-player replication. Delivering `M5`'s blueprints and Tier 2–3 parts (hydraulics and steel) first makes `M6` haulers richer and easier to iterate on.

## The order of work

| Stage | Status | Deliverable | Exit gate | Plan |
| --- | --- | --- | --- | --- |
| **M0 · Agree on the prototype** | In progress (`GW-001` headless pass) | Three decision briefs and five grey-box trials (`GW-001`–`GW-005`) covering moving decks, compound actuators, SDF terrain, mass conservation and 4P authority. | All five trials pass on the reference PC with recorded frame-time and memory metrics; all three decision briefs merged to `main`. | [m0-spikes](docs/roadmap/m0-spikes.md) |
| **M1 · Build by hand** | Planned | First-person test yard, `WorldAuthority` command pipeline, parametric beams/decks/anchors, precise placement, pre-commit warnings, undo and save v1. | Two builders make distinct platforms/bridges; warnings fire before invalid edits; undo and reload preserve exact transforms, joints and material counts. | [m1-build-by-hand](docs/roadmap/m1-build-by-hand.md) |
| **M2 · Make it move** | Planned | Hinge, winch/cable/rails, ram, shafts/gears/belts, motion-sweep preview, power network, limit stops, Safe Reset and 4 legible states. | Same kit (no recipe) builds a drawbridge and a loaded `12 m` lift; each finishes 20 cycles, halts cleanly on obstruction and recovers exact phase after reload. | [m2-make-it-move](docs/roadmap/m2-make-it-move.md) |
| **M3 · The quarry with a friend** | Planned, first target | Quarry map that can be dug everywhere, two-player co-op, mining, logistics, starter miner/crusher/smelter, scoreboard and conservation verifier. | Batch lift, continuous ramp and a third open layout pass `>= 20 ingots` in `<= 5 min` unattended; fault run conserves exact `60 ore-equivalents`. Two players on two computers finish it together, including a reconnect. | [m3-quarry-vertical-slice](docs/roadmap/m3-quarry-vertical-slice.md) |
| **M4 · Dig anywhere, together** | Planned | One hand-made world, larger than the quarry, that can be dug anywhere, chunk streaming with border pinning, off-screen analytical sim on `WorldLedger`, and 4-player listen-server co-op with per-assembly locks. | Across streaming, competing edits, mid-cycle reconnect and reload, all peers see one terrain state, one machine state and exact conserved cargo. | [m4-shared-world-and-coop](docs/roadmap/m4-shared-world-and-coop.md) |
| **M5 · Make expansion worthwhile** | Planned | Editable blueprints (`<= 8.0 ms` stamp), modular custom processors, Tiers 2–5 regional tech chains and bottleneck inspector. | Fresh player scouts a second region, unlocks and retrofits a working line, saves a blueprint, and a teammate stamps and edits it in co-op. | [m5-progression-and-blueprints](docs/roadmap/m5-progression-and-blueprints.md) |
| **M5b · Something lurks below** | Started: one grub and two traps in a test burrow | Creatures that wake when players dig deep, warnings, defenses built from the normal parts, hand weapons, damage and repair. | Two players wake a creature, hold it off with something they built and by fighting, repair the damage and lose no cargo, including a reload during the attack. | [m5b-something-lurks-below](docs/roadmap/m5b-something-lurks-below.md) |
| **M6 · Put the factory on wheels** | Planned | Vehicle hubs, suspension, steering, onboard power, cargo locks, outpost docking and post-M6 experiment Go/No-Go gate. | Player-built hauler transports iron between streamed outposts, docks, unloads with zero loss and survives save/reconnect. Verdict recorded for `M6.4` experiments. | [m6-vehicles-and-docking](docs/roadmap/m6-vehicles-and-docking.md) |
| **M7 · Test scale and release readiness** | Planned | Busy-factory profiling, save migration & backups, accessibility/comfort polish and blind solo + 4P playtests. | Measurements meet locked M0 budgets, zero open P0 defects, and team records a release, retest or scope decision. | [m7-scale-and-release](docs/roadmap/m7-scale-and-release.md) |

Keep earlier tests in each new build. See [The Goblin Quarry](docs/quarry-test.md) for the first end-to-end goal, the [game outline](docs/game-outline.md) for the scope boundary, and the locked design plans for [Materials](docs/materials-plan.md), [Zero-to-Factory Crafting](docs/crafting-system.md), [Open Areas (`M4`–`M6`)](docs/open-areas-plan.md), and [Story, Workforce & UX](docs/world-and-ux-plan.md).

## Architectural spine (built once in M1, reused through M7)

*Implementation note:* `World` (`game/world.gd` backed by `factory/rules/src/commands.rs`) implements `WorldAuthority` and `WorldLedger`. Saves currently use `version = 2` (with automatic v1 block-terrain migration on load and a rolling `.bak` backup on save).

1. **Single-authority command pipeline (`WorldAuthority`):** Every build, resize, carve, lever, item transfer and blueprint action flows through one validated, serializable command layer powering Undo/Redo, Save/Load, Blueprints and 4P Co-op.
2. **Compound `Assembly` + controlled `Actuator` physics:** Rigidly joined parts compile into one body with multiple collision shapes; actuators drive child assemblies parametrically with torque limits and swept obstruction probes (extending [`trials/gw-001/elevator.gd`](trials/gw-001/elevator.gd)). Dynamic `RigidBody3D` is reserved for loose cargo and `M6` vehicles.
3. **Separate power & control graphs:** Power tracks RPM, torque, load and overload stall; control tracks clean state transitions (`extend`, `retract`, `reverse`, `toggle`, `stop`). Every powered part displays four accessible states: **`Idle`**, **`Powered`**, **`Stalled`** and **`Blocked`**.
4. **Canonical mass-conserving item ledger (`WorldLedger`):** Every ore, charcoal and ingot has exactly one authoritative owner at any tick, enforcing conservation by construction and sharing exact recipes between nearby visual machines and unloaded analytical ticks.
5. **Smooth SDF terrain everywhere + anchor contract:** One kind of land for ground, cliffs and soil, saved as sparse per-chunk SDF deltas, paired with *Flatten/Grade*, auto-embedding foundation legs, crumb cleanup and defined anchor-loss behavior.
6. **Pre-commit construction feedback:** Validate attachments, intersections, support loss and ghost motion sweeps **before** committing changes or powering machinery.

## Part kit evolution matrix (`M1`–`M6`)

| Milestone | New parts added | Example contraptions unlocked |
| --- | --- | --- |
| **`M1`** | Beams, decks, lips, supports, brackets, auto-embedding anchors, crates, mounts | Static bridges, platforms, multi-level scaffolding, storage yards |
| **`M2`** | Hinge/pivot, winch drum, cable path, guide rails, ram/screw drive, shaft, bearing, bevel gear, rope belt, lever, clutch/reverser, limit stop, gauges | Hinged drawbridge, guided `12 m` freight lift, automated reversing shuttle |
| **`M3`** | Pickaxe (Carve + Flatten/Grade), hopper, gravity chute, powered slat belt, tipper/cage coupler, powered miner, starter crusher, charcoal smelter, receiving chest | Full automated quarry (lift, ramp, or hybrid third solution) |
| **`M5`** | Blueprint kit, modular feed chute, cam-driven drop hammer, crushing rollers, hydraulic ram, steel beams/gears/rails, braided silk cable, runic relay | Custom ore processors, deep-shaft heavy hoists, rail transfer, remote gorge gates |
| **`M6`** | Wheel hubs, suspension mounts, steering hinges, onboard engine/flywheel, operator seat, cargo locks, docking clamp & funnel | Player-built ore hauler, outpost transfer dock, (gated) rail locomotive |

## Production and exploration beyond the quarry

| Tier / Discovery | Example chain | What the player can now do | Bottleneck solved |
| --- | --- | --- | --- |
| **T1 · Oak and iron in the quarry** *(M3)* | Logs to charcoal. Ore to crushed ore to ingots to fittings. | Replace hand hauling with powered shafts, slat belts and a winch. | Hand mining & hauling up a `12 m` cliff |
| **T2 · Copper in a flooded gallery and marsh slime** | Copper tubing plus a forged rod, treated seals and oil to a hydraulic ram. | Control the stroke of a bridge, press or tipper. | Finicky timing & limited winch geometry |
| **T3 · Limestone and coal in a mountain seam** | Iron, flux and fuel to steel, gears and rails. Slag becomes fill. | Move heavier loads and connect a distant mine. | Torque stalls & long-distance bulk hauling |
| **T4 · Spider silk in a fungal cavern** | Spin silk into braided cable and reinforce a drum. | Lift a load from a shaft that breaks a basic rope's rated limit. | Rope rated-load limits in deep shafts |
| **T5 · Crystals in a ruined workshop** | Refine crystal and wind silver into a runic relay. | Control a remote gate without running a shaft across the gorge. | Impractical mechanical linkages over gorges |

These chains are design examples. The free-build yard exposes test parts before their campaign recipes exist. The first quarry includes the lifting kit, so the mine never depends on its own output to start.

## Continuous headless regression test ladder

Following [`trials/gw-001/lift_test.gd`](trials/gw-001/lift_test.gd) (`godot --headless --fixed-fps 60 ...`), keep every earlier test green as each milestone lands:

| Added in | Automated headless test | Core invariant protected |
| --- | --- | --- |
| **`M0` / `M1`** | `test_build_save_undo.gd` | Build, resize, group, undo/redo, save, reload → exact transforms, connectivity, part counts |
| **`M2`** | `test_lift_and_bridge.gd` *(evolves `GW-001` & `GW-002`)* | 20 cycles each + obstruction stall (`<= 2` ticks) + mid-cycle reload → bounded drift, zero cargo loss |
| **`M3`** | `test_quarry_fixture.gd` *(evolves `GW-004`)* | Automated Lift & Ramp layouts → `>= 20 ingots` in `<= 300 s` + fault run asserts `60 ore-equivalents` |
| **`M4`** | `test_stream_and_coop.gd` *(evolves `GW-005`)* | Chunk unload/reload + 4P command authority conflict + mid-cycle reconnect → zero desync or loss |
| **`M5`** | `test_blueprint_and_processors.gd` | Stamp/mirror blueprint (`<= 8.0 ms`) + cam-hammer vs. roller crusher → identical conserved mass output |
| **`M5b`** | `creature_gates.gd` | Wake, block, save and reload during an attack → same creature, same damage, conserved cargo |
| **`M6`** | `test_hauler_docking.gd` | Loaded hauler crosses streamed border, docks, unloads, reloads → conserved cargo & intact chassis |

## Long-term engineering experiments

The goal is a shared set of parts for stationary machines, vehicles and moving factories. Give each experiment a small proof (`GW-xxx`) before expanding it.

- **Custom production (`M5.2`).** Run the same ore through rollers and a cam-driven hammer. Each method must produce a valid, conserved output with different power and space costs.
- **Automated excavation (`M6.4` gate).** Cut a short gallery, sort the spoil and account for every item before scaling up to a mountain borer.
- **Water engineering (`M6.4` gate).** Divert a local stream through a wheel and sluice. Verify downstream behavior and reload before attempting a connected watershed.
- **Advanced motion (`M6.4` gate).** Test a rail locomotive first, then a walking rig or lifting envelope only after a loaded hauler can cross a streamed boundary safely. Keep transport, cargo and blueprint rules consistent.

## Decisions and fallback plans

| Question | Evidence to collect | If the cost is too high |
| --- | --- | --- |
| Which engine and physics approach fit the team? | **Locked ([Decision 001](docs/decisions/001-engine-and-physics.md)):** Godot 4.8 + Jolt + compound assemblies, with the factory rules in Rust; verify `GW-002` & `GW-003` budgets on reference PC. | Move other measured hot loops to Rust or another GDExtension; keep parametric actuators; if smooth land misses budget in `GW-003`, store it as `0.5 m` blocks under the same smooth skin. |
| Can terrain and machines stream together? | Cut across a boundary under a loaded lift, leave, return and check anchors and cargo (`M4`). | Pin active machines. Lower the detail of far land, then the size of the world ([Decision 004](docs/decisions/004-dig-anywhere.md)). Keep water local to tested basins. |
| Can distant factories keep running? | Compare a loaded line with the same timed inputs outside the active area (`GW-004`, `M4.2`). Check mass balance and restart. | Simulate quantities at a lower rate beyond view using `WorldLedger`. Retain visible motion nearby. |
| Can players edit a shared mechanism? | Attempt competing edits on the same joint across 4 peers, then disconnect mid-cycle (`GW-005`, `M4.3`). | Have one authority accept each edit once. Lock just the contested assembly and show the owner. |
| Can creatures follow tunnels that keep changing? | One creature, four players and constant digging (`GW-006`, `M5b.1`). | Let creatures come out of the rock at set spots near players. |
| Does hand fighting feel right for guests in co-op? | One weapon, one creature, two computers (`GW-007`, `M5b.2`). | Use fewer, slower creatures with clear wind-ups. |
| When should content grow? | Compare unaided builds, time to first motion, jams and throughput across two layouts (`M3`). | Improve tools and feedback before adding another ingredient or biome. |
