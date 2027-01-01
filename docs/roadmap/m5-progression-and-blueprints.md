# M5 · Make Expansion Worthwhile (Blueprints, Modular Processors & Tiers 2–5)

**Status:** Planned
**Goal:** Turn the quarry sandbox into a rewarding exploration-and-engineering loop where every discovery removes a real bottleneck players just felt.
**Dependencies:** [M4 exit gate](m4-shared-world-and-coop.md) passed *(can run in parallel with [M5b](m5b-something-lurks-below.md) creatures and early [M6](m6-vehicles-and-docking.md) vehicle prototyping)*
**Decisions:** [002 Building & Parts](../decisions/002-building-and-parts.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages

- **`M5.1` Editable Blueprints & Subassemblies:**
  - Capture any player-built mechanism/assembly as a blueprint with material bill, rated torque/load summary, and live ghost motion preview.
  - Place, rotate, mirror, share directly with co-op teammates, and edit individual parts after stamping (must meet `<= 8.0 ms` stamp budget).
- **`M5.2` Modular "Design Your Own Processor" Kit:**
  - Deconstruct starter machines into composable pieces: **feed hopper**, **drive coupling**, **cam-driven drop hammer** vs. **powered crushing rollers**.
  - Both processors turn `raw ore -> crushed ore` with identical conserved output but distinct footprint, torque demand, speed, and noise/feel. Keep the starter crusher useful as a compact baseline.
- **`M5.3` Regional Discovery & Tech Chains (Tiers 1–5):** Roll out one region at a time using the quarry test discipline — prove the bottleneck first, then add the region.

| Tier / Region | Resources Discovered | Example Production Chain | New Capability Unlocked | Bottleneck Solved |
| --- | --- | --- | --- | --- |
| **T1 · Quarry** *(M3)* | Oak, Iron Ore, Stone | Logs → Charcoal; Ore → Crushed Ore → Ingots → Fittings | Shafts, gears, winch, slat belts, starter miner/crusher/smelter | Hand mining & carrying baskets up a `12 m` cliff |
| **T2 · Flooded Gallery & Marsh** | Copper, Marsh Slime, Oil | Copper tubing + forged rod + treated seals + oil → **Hydraulic Ram** | Controlled linear stroke (heavy drawbridges, presses, tippers) | Finicky timing & limited winch geometry |
| **T3 · Mountain Seam** | Coal, Limestone | Iron + limestone flux + coal → **Steel, Heavy Gears, Rails** *(slag → fill)* | High-torque drives, heavier loads, rail tracks, modular processors | Torque stalls & long-distance bulk hauling |
| **T4 · Fungal Cavern** | Spider Silk | Spun silk → **Braided Heavy Cable** & Reinforced Drum | Deep-shaft high-load hoisting | Basic rope rated-load limits in deep shafts |
| **T5 · Ruined Workshop** | Crystals, Silver | Refined crystal + silver winding → **Runic Relay** | Remote/wireless control signals across gorges | Impractical mechanical linkages over long spans |

*(The first quarry always includes the starter lifting kit so the mine never deadlocks on its own output to begin.)*

- **`M5.4` Exploration & Optional World Flavor:**
  - Scouting beacons/markers, audio-visual landmark cues (roaring underground river, flooded gallery glow, ruined goblin contraptions players can inspect, salvage, or blueprint).
  - Optional flavor only: quirky goblin helpers and small trading posts — strictly non-mandatory, no economy simulation.
- **`M5.5` Builder Quality of Life:** Paint/material finishes, blueprint library folders, and an in-world **Load & Bottleneck Inspector** highlighting torque draw, RPM drop, overloaded beams, and starved/blocked buffers.

## Exit Gate

A fresh player scouts a second region without outside documentation, understands the next unlock, manufactures the new part (for example, hydraulic ram), retrofits an existing working quarry line, saves a blueprint, and a teammate stamps and modifies it in co-op.

## Fallback Trigger

If regional authoring slows tool iteration, halt adding new ingredients/biomes until unaided build tests show smooth time-to-first-motion and clear jam diagnostics.

## Regression Test Added

`test_blueprint_and_processors.gd` — stamp/mirror blueprint (`<= 8.0 ms`) + cam-hammer vs. roller crusher → identical conserved mass output.
