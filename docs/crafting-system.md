# Goblinworks · Zero-to-Factory Crafting System

**Status:** Locked design specification
**Related:** [Game Outline](game-outline.md) · [Materials Plan](materials-plan.md) · [Open Areas Plan](open-areas-plan.md) · [World & UX Plan](world-and-ux-plan.md) · [ROADMAP](../ROADMAP.md)

## Core Design Rules

- **Component + Build-Mode Model:** Craft universal components (**Rope**, **Iron Fittings**, **Iron Mechanisms**) at stations and spend them directly in Build Mode (`B`) with **100% material refund on part removal**.
- **True Empty-Hands Campaign Start:** No pre-built `Crusher -> Smelter -> Chest` or free tool crates. Wake up empty-handed, gather sticks, flint cobbles, and reeds, pocket-craft crude stone tools (`C`), and build your own **Hand Crusher, Brick Smelter, Chest, and Workbench/Anvil upgrades** from scratch.
- **Permanent Tool Tier Upgrades:** **Crude Stone/Wood -> Forged Iron -> Act 3 Steel** — faster swing speed, wider dig/fill radius, and access to harder rock/ore tiers with **zero tool breakage chores**.
- **Ore Is Carried by Hand, a Little at a Time:** in a campaign each goblin holds at most 8 mined ore of their own, so a cliff calls for a lift, belt or cart. Building materials belong to the whole crew. Free-build has no limit.
- **Free-Build Sandbox Compatibility:** Free-build mode (`gated == false`, used by the Creative Yard and automated Quarry tests in [`game/tests/run_tests.gd`](../game/tests/run_tests.gd)) keeps full unlocked parts and unlimited stock.

---

## 1. The 5-Stage "Nothing to Factory" Loop

1. **Stage 0 · Bare Hands (Collapsed Chamber & Ravine):** Snap **Dry Sticks** off dead roots and bushes, pry **Flint** out of the rock, and cut **Reeds** by the water with `E`.
2. **Stage 1 · Pocket Crafting (`C` or `Tab -> Pocket Craft`, No Bench Required):**
   - **Crude Stone Pick** (`2 Sticks + 3 Flint + 1 Fiber`) — Breaks soft rockfall & surface iron vein.
   - **Crude Stone Hatchet** (`2 Sticks + 2 Flint + 1 Fiber`) — Chops fallen oak logs & trees into **Timber**.
   - **Wooden Spade** (`2 Sticks + 1 Flint + 1 Fiber`) — Digs soft dirt/clay & fills ditches.
   - **Hemp Rope** (`2 Fiber -> 1 Rope`) — Bindings, belts, winches, and pulley lines.
   - **Wooden Builder's Mallet** (`2 Timber + 1 Rope`) — Unlocks **Build Mode (`B`)** for structural timber and early stone/timber stations.
3. **Stage 2 · Early Camp Refining (Timber & Stone -> First Iron):**
   - Build your own **Hand Crusher (`3 Timber`)**, **Brick Smelter (`3 Timber`)**, and **Receiving Chest (`1 Timber`)**, bake **Charcoal** (`2 Timber -> 2 Charcoal`), mine raw iron ore, hand-crank the Crusher (`Hold T`), and smelt your first **Iron Ingots**.
4. **Stage 3 · Camp Workbench & Blacksmith Anvil (Forged Iron Tools, Workwear & Machine Components):**
   - **Forged Iron Pickaxe** (`2 Iron Ingots + 1 Timber + 1 Rope`) — `1.6x` faster rock mining & wider carve radius.
   - **Forged Iron Felling Axe** (`2 Iron Ingots + 1 Timber + 1 Rope`) — Faster tree felling & log splitting.
   - **Iron Shovel, Rake & Grader** (`2 Iron Ingots + 2 Timber`) — Full earthwork radius + unlocks **Rake (Level)** and **Grader (Ramp)**.
   - **Iron Builder's Wrench** (`1 Iron Ingot + 1 Timber`) — Full Build Mode speed, linking, Safe Reset, and retrofits.
   - **Miner's Candle-Cap** (`1 Rope + 1 Charcoal`) — Hands-free flickering underground headlamp.
   - **Brass/Iron Tinker's Goggles** (`1 Iron Fitting + 1 Rope`) — Keeps machine RPM/state badges visible while holding hand tools.
   - **Iron Fittings** (`1 Iron Ingot -> 2 Fittings`) & **Iron Mechanism** (`2 Iron Ingots + 1 Timber -> 1 Mechanism`).
5. **Stage 4 · Automated Workshop (`M5.2`):** Waterwheel-driven Sawmill and Trip-Hammer Forge automate plank, fitting, and mechanism production into storage chests.

---

## 2. Machine Part Cost Matrix (Campaign Mode, 100% Refund on Remove)

| Category | Part (`Kind`) | Timber | Rope | Iron Fittings | Iron Mechanism |
| --- | --- | :---: | :---: | :---: | :---: |
| **Structure** | `beam` *(per 3 m)*, `deck` *(per 2 m²)*, `chute` *(per 2 m)* | 1–2 | — | — | — |
| **Bootstrap Stations** | `chest` | 1 | — | — | — |
| **Bootstrap Stations** | `crusher`, `smelter` | 3 | — | — | — |
| **Lighting** | `torch` | 1 | — | — | — |
| **Lighting** | `post_lantern`, `work_lamp` | 1 | — | 1 | — |
| **Storage & Hoppers** | `bin`, `hopper` | 2 | — | 1 | — |
| **Water & Belts** | `wheel` *(Waterwheel)* | 4 | 1 | 2 | — |
| **Water & Belts** | `pulley`, `slat_belt` *(per 2 m)* | 1–2 | 1 | 1 | — |
| **Water & Belts** | `clutch` | 1 | 1 | 1 | — |
| **Lifting & Motion** | `hinge`, `sheave`, `tipper` | 1 | 1 | 1 | — |
| **Lifting & Motion** | `winch`, `ram` | 2 | 1 | 2 | 1 |
| **Gears & Shafts** | `shaft` *(per 3 m)*, `joint` | 1 | — | 1 | — |
| **Gears & Shafts** | `gear`, `bevel` | 1 | — | 1 | 1 |
| **Extraction** | `miner` *(Auto-Miner)* | 3 | 1 | 2 | 1 |
| **Logic & Control** | `lever`, `trip`, `linkage` | 1 | — | 1 | — |
| **Logic & Control** | `governor`, `timer` | 1 | — | 1 | 1 |
