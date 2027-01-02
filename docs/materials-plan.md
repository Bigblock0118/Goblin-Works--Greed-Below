# Goblinworks · Materials & Resource Usage Plan

**Status:** Locked design plan (Acts 1–5)
**Related:** [Game Outline](game-outline.md) · [Art Style](art-style.md) · [Crafting System](crafting-system.md) · [Open Areas Plan](open-areas-plan.md) · [World & UX Plan](world-and-ux-plan.md) · [ROADMAP](../ROADMAP.md)

This plan defines every raw resource, refined material, byproduct, and structural upgrade across **Acts 1–5**, designed around four rules:
1. **Every material does 2+ physical jobs** (no dead single-recipe intermediate clutter).
2. **Softlock-proof Act 1 renewables** (regrowing Oaks/Pines, Charcoal Kiln, stream Clay, waterside Reeds).
3. **In-place retrofitting** ([Decision 002](decisions/002-building-and-parts.md)): click existing beams, ropes, gears, or pipes to reinforce them without demolishing working machines.
4. **Material tells you the job** ([Art Style](art-style.md)): reuses the 24 PBR materials already in [`art/textures/src/materials.rs`](../art/textures/src/materials.rs), adding only 8 lightweight scan-tints/painted surfaces across Acts 2–5.

---

## 1. Raw & Refined Materials by Act

### Act 1 · The Ruined Quarry & Stream (`T1` — Wood, Brick, Rope & Iron)

| Material | How Gathered / Made | Primary Uses | Secondary / Slapstick Uses |
| --- | --- | --- | --- |
| **Timber** | Axe on regrowing **Oaks & Cliff Pines** (multi-chop felling + log bucking) | Beams, Decks, Waterwheels, Wooden Pipe/Flume staves | Burned in **Charcoal Kiln** (`2 Timber -> 2 Charcoal`) so fuel never runs out |
| **Pine Pitch** | Bonus drop when bucking **Cliff Pines** | **Tossable Scouting Torches** (`1 Timber + 1 Pitch`), caulking early wooden water chutes | Sticky pitch patches slow down pursuing deep critters later |
| **Stone** | Pickaxe on `quarry_rock` | Shovel/Grader fill, ramps, counterweight ballast in lift cages | Dressed at Workbench (`2 Stone -> 1 Cut-Stone`) |
| **Cut-Stone** | Dressed from `Stone` | **Zero-sag Masonry Foundations**, bridge abutments, waterproof Marsh pilings | Heavy counterweight blocks for trebuchets / ore-chucking catapults |
| **Stream Clay** | Shovel on wet creek/river banks | Fired (`2 Clay + 1 Charcoal -> 2 Furnace Brick`) | Quick mud-patch temporary leak stopper |
| **Furnace Brick** | Fired from `Stream Clay` | **Charcoal Kiln**, **Smelter**, **Camp Brazier**, **Steam Firebox**, smoking chimneys | Heat-proof floor tiles around boilers/forges |
| **Reeds / Fiber** | Cut along stream banks & marsh shallows | Twisted into **Hemp Rope** (`2 Fiber -> 1 Rope`) and woven into **Canvas** (`3 Fiber -> 1 Canvas`) | Thatch/bedding props for recruited Goblin Crew |
| **Hemp Rope & Canvas** | Crafted from `Reeds / Fiber` | **Winch Lift Ropes** (rated for shallow `12–20 m` lifts), **Drive Belts**, **Windmill Sails**, **Bellows**, **Rag-Chute** | **Tattered Goblin Banners** flapping on tall builds |
| **Charcoal** | Baked from `Timber` in **Charcoal Kiln** | **Smelter fuel** (`2 Crushed Iron + 1 Charcoal -> 1 Iron Ingot`), **Post Lantern** fuel | Early low-output Steam Boiler fuel & Blasting Keg powder |
| **Iron Ore -> Iron Ingot** | Pickaxe / Miner on Quarry vein -> Crusher -> Smelter | Forged into **Iron Fittings** & **Iron Mechanisms**, **Iron Tool Set**, **Iron-Strapped Oak** retrofit | Iron ochre + boiler soot mixes into **Goblin Red Paint** (chipped red planks matching reference art) |

---

### Act 2 · Flooded Marsh & Drowned Galleries (`T2` — Hydraulics, Steam & Brass)

| Material | How Gathered / Made | Primary Uses | Secondary / Slapstick Uses |
| --- | --- | --- | --- |
| **Copper Ore -> Copper** | Mined from damp verdigris veins in Flooded Galleries -> Smelted | **Crude Steam Boilers**, **Pressurized Copper Water Pipes**, **Hydraulic Ram** cylinders | Warm hammered copper roofs, cooking-pot helmets & Screaming Kettle Steam-Lances |
| **Marsh Slime** | Scooped (`Shovel` / bucket) from reed-bed slime pools | **Pipe Joint Sealant** (cuts crude pipe pressure loss & leaks in half) | **Bouncy Slime Cushion Pads** at the bottom of shafts (saves falling goblins & bounces dropped ore into hoppers) |
| **Rock Oil** | Collected/pumped from western shale seeps | **Hydraulic Ram** working fluid; **Waterproof Oil Work-Lamps** (bright, immune to cave spray) | **Bearing Lubricant** (widens a machine's max RPM limit before stalling) |
| **Brass** | Alloyed (`1 Copper + 1 Iron + Limestone/Flux` or salvaged from ruins) | **Diegetic Pressure & RPM Gauges**, **Pipe Check-Valves**, **Brass Tinker's Goggles** | **Screaming Tea-Kettle Boiler Whistles** (shrieks before an over-pressured boiler puffs soot) |

---

### Act 3 · Mountain Seam (`T3` — High Heat, Steel & Heavy Haulage)

| Material | How Gathered / Made | Primary Uses | Secondary / Slapstick Uses |
| --- | --- | --- | --- |
| **Coal** | Mined from dark horizontal cliff seams (`Y = +44..+50 m`) | High-heat **Blast Furnace** fuel; **2.5x power duration** in Steam Boilers | Dense black smoke plumes visible across the entire valley |
| **Limestone** | Mined from pale cliff strata (`Y = +34..+64 m`) | **Blast Furnace Flux** for Steel; crushed into **Mortar** for tall stone piers | Pale gravel switchback surfacing |
| **Steel** | `2 Iron + 1 Coal + 1 Limestone -> 2 Steel + 1 Slag` (Blast Furnace) | **In-Place Steel Beam/Gear/Shaft Retrofit** (spans `50 m` gorges, zero torque shear), **Steel Rails**, **Forged Leak-Free Pipes**, Modular **Cam-Hammers & Rollers** | Heavy drop-gates & armor plates against `M5b` tunnel creatures |
| **Slag** *(Byproduct)* | Automatic byproduct of Steel smelting | **Packed Slag Roadbeds & Embankments** (`+25%` goblin sprint speed & `M6` wheeled hauler grip) | Cheap bulk fill for marsh causeways so no Stone is wasted |

---

### Act 4 · Fungal Cavern (`T4` / `M5b` — Deep Hoisting & Defenses)

| Material | How Gathered / Made | Primary Uses | Secondary / Slapstick Uses |
| --- | --- | --- | --- |
| **Spider Silk -> Braided Cable** | Harvested from cavern webs -> Spun at Loom/Workbench | **In-Place Braided Cable Retrofit** (lifts heavy ore cages `50+ m` up the Roaring Sink without snapping), High-Speed Drive Belts & Ziplines | **Spring-Loaded Silk Snare / Tripwire Traps** that tangle awakened cavern creatures |

---

### Act 5 · Ruined Workshop & Under-Crag (`T5` — Runic Industry)

| Material | How Gathered / Made | Primary Uses | Secondary / Slapstick Uses |
| --- | --- | --- | --- |
| **Raw Crystal -> Runic Crystal** | Mined in deep Under-Crag rift (`Y = -36..-68 m`) -> Cut at Workshop | **Runic Relays** (wireless lever/trip/clutch control across the `50 m` Split Gorge), **Permanent Runic Flood-Beacons** (fuel-free teal glow) | Resonant chime alarms when deep creatures approach |
| **Silver Ore -> Silver Wire** | Mined beside deep crystal fissures -> Drawn into wire | **Runic Relay Windings** (`1 Crystal + 1 Silver + 1 Cut-Stone`), precision high-RPM governors | **Creature-Ward Inlays** on deep shaft gates |

---

## 2. The Four In-Place Retrofit Ladders

Clicking an already-built part while selecting **Retrofit / Upgrade** swaps its tier in-place while keeping all connections, belts, and cargo intact:

1. **Structural Spans:** Rough Oak (`6 m` span) -> Iron-Strapped Oak (`14 m` span) -> Forged Steel (`30 m+` gorge bridges).
2. **Ropes & Belts:** Hemp Rope (`18 m` shallow lift) -> Leather-Laced Belt (`15 m` high-torque drive) -> Braided Spider Silk (`60 m` deep-shaft heavy hoist).
3. **Water & Steam Pipes:** Pitch-Caulked Wood Flume (open gravity, leaks) -> Crude Copper Pipe (pressurized, joint sprays sealable with Marsh Slime) -> Forged Steel & Brass Pipe (high PSI, zero leaks).
4. **Player Lighting:** Pine-Pitch Torch -> Charcoal Post Lantern -> Oil Work-Lamp & Runic Floodlamp.

---

## 3. Mapping to `art/textures/src/materials.rs`

*Goblinworks* reuses the 24 finished PBR materials in [`art/textures/src/materials.rs`](../art/textures/src/materials.rs), adding only 8 lightweight scan-tints/painted surfaces as Acts 2–5 roll out (`goblin_red_wood`, `clay_ground`, `copper_ore`, `marsh_slime`, `coal_seam`, `limestone`, `steel_plate`, `crystal_raw`).
