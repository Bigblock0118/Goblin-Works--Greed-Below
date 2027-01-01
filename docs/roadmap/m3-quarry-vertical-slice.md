# M3 · The Quarry with a Friend (First Complete Playable Loop)

**Status:** Planned. This is the first target: finish it before adding regions, vehicles or creatures.
**Goal:** Deliver the complete vertical slice defined in [The Goblin Quarry](../quarry-test.md) — hand mining, SDF terrain shaping, automation, conservation auditing, and open-ended problem solving, alone or with a friend.
**Dependencies:** [M2 exit gate](m2-make-it-move.md) passed
**Decisions:** [001 Engine & Physics](../decisions/001-engine-and-physics.md) · [002 Building & Parts](../decisions/002-building-and-parts.md) · [003 Quarry & Network](../decisions/003-quarry-and-network.md) · [004 Dig Anywhere](../decisions/004-dig-anywhere.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages

- **`M3.1` The Goblin Quarry Map & Smooth SDF Terrain:**
  - `12 m` ravine with exposed iron vein (`60` accessible ore in scored mode), fixed stream power takeoff, rim receiving chest, and foreman's notice board (*"Get the iron up here. How is your problem."*).
  - The ground, cliffs and soil are one smooth SDF land from `GW-003`, and all of it can be dug. The game already works this way, up to 27 m from the middle of each site and 15 m deep.
  - Hand pickaxe with **Free Carve** + **Flatten/Grade** mode (cut a level smelter pad or smooth diagonal shelf); crumb cleanup removes tiny floating debris; excavated stone outputs usable construction stock.
- **`M3.2` Material-Handling & Logistics Kit:**
  - **Hopper** (intake buffer)
  - **Gravity Chute** (angled slide)
  - **Powered Slat Belt** (continuous uphill/flat transport)
  - **Tipper / Cage Coupling** (batch transfer onto guided lifts)
  - **Storage Bin / Receiving Chest** (with full-output backpressure signaling).
- **`M3.3` Starter Processing Machines (Conserving Recipes):**
  - **Powered Miner:** `12 ore/min` when powered and facing exposed ore vein.
  - **Ore Crusher:** `12 ore/min`, `1 raw ore -> 1 crushed ore`.
  - **Charcoal Smelter:** `6 ingots/min`, `2 crushed ore + 1 charcoal -> 1 ingot` (pre-loaded with `30 charcoal` in scored mode; fuel charged cleanly on completion or tracked explicitly as reserved).
- **`M3.4` Scoreboard, Telemetry & Conservation Verifier:**
  - Rim scoreboard displays delivered ingots, rolling ingots/min, elapsed time from power-on (including travel time), remaining input, in-flight inventory, and next bottleneck hint.
  - Dry-run reset restores exact initial fixture (`60 ore`, `30 charcoal`, empty buffers, `0 ingots`).
  - Built-in **mass-conservation auditor** counts iron across deposit, machines, transit slots, loose bodies, and storage (`ingot × 2`), asserting `60 ore-equivalents` and preventing double-crediting the same ingot.
- **`M3.5` Starter Kit & First-Pass Goblin Presentation:**
  - Editable starter kit (beams, platforms, joints, lift gear, belts, PTO, miner, crusher, smelter, bins, controls) plus an **optional** editable example build.
  - First cohesive medieval-fantasy art & audio pass: crooked oak, battered copper, mismatched rivets, rope lashings, leather seals, carved runes, green goblin hands at goblin eye height, readable state silhouettes.

- **`M3.6` Two-Player Co-op:**
  - A friend can join, build, dig, run machines, leave and reconnect, using the host's authority from `GW-005`.
  - The host sends what changed, including accepted digs, instead of the whole game state. A joining player gets a full snapshot.
  - Competing edits resolve the same way for both players, and the other player's goblin is visible.

## Exit Gate (Synced with [quarry-test.md](../quarry-test.md))

1. **Batch Lift layout** delivers **`>= 20 ingots` in `<= 5 minutes` (`300 s`)** unattended (`>= 4 ingots/min` avg, ideal `6 ingots/min`, min `40 ore` + `20 charcoal`).
2. **Continuous Ramp / Slat Belt layout** delivers **`>= 20 ingots` in `<= 5 minutes`** unattended with identical fixtures and rates.
3. **Third creative layout** (for example, angled skipway/tram or hybrid hoist-chute) is verified achievable with the same kit *(PR #1 Q2)*.
4. **Fault run:** Fill receiving chest → cut power with suspended load → save & reload → restore power & clear outlet → visible stall, retained cargo, automatic recovery, and **exact `60 ore-equivalents` conserved**.
5. **Creative-freedom checks (all 4 from [quarry-test.md](../quarry-test.md)):**
   - Two players with identical parts and no recipe build both a bridge and a lift.
   - Pre-commit warnings verified for moving a mount, changing material, and deleting a loaded support; undo/reload preserves last valid assembly.
   - One player changes a stop while the other starts the lift, and both see the same result.
   - Fresh unguided tester explains what jammed the line and names which new part they want to build next.

6. **With a friend:** two players on two computers start from an empty quarry and finish the goal together. One of them disconnects during a lift cycle and rejoins. Both have the same land, machines and iron count afterwards.

## Fallback Trigger

If loose physical ore on belts/chutes/cages causes bounce drift or frame drops, render transit ore as **slotted kinematic cargo visuals** backed directly by `WorldLedger`, keeping dynamic `RigidBody3D` only when items are explicitly dropped loose.

## Regression Test Added

`test_quarry_fixture.gd` *(evolves `GW-004`)* — automated Lift & Ramp layouts → `>= 20 ingots` in `<= 300 s` + fault run asserts `60 ore-equivalents`. A host and a guest also dig, build and reconnect, and their state hashes match.
