# Goblinworks · One-World Map Plan

**Status:** Design plan (authoring guide for `M3`–`M6`)

> [!NOTE]
> **Built so far:** one continuous, diggable valley with seven areas (camp yard, quarry, grove, marsh, mountain, cavern, workshop) that can all be reached on foot. Game coordinates put the camp at the origin, so add `200` to this plan's `X` to find a place in the game. Roads, tunnels and the ground between areas are drawn through the lines in `trails()` in `game/geo.gd`, and `footprints()` says where each area makes its own land.
>
> **The Split Gorge:** two gaps, 13 m and 29 m, with a ruined pier between them. Over the gorge, everything built has to be held by solid rock through the parts it touches: oak reaches 6 m out, iron-strapped oak 14 m and steel 30 m. So the first gap takes strapped oak and the second takes steel. Posts from the bottom help, and loose fill does not. The rule is in `factory/rules/src/span.rs`. Whoever falls in walks out by an old mine slope to the mountain road.
>
> **Water:** `streams()` in `game/geo.gd` gives the creek and the gorge river, and `MARSH_WATER` the level of the marsh. `game/valley_water.gd` draws them. Water does not flow into holes that players dig.
>
> **The wider valley:** the map is about 1,350 m by 1,280 m, larger than section 2 says. Five rivers cross it (`game/wilds.gd`), roads and the gorge bend, and boulder fields stand in the wild parts (`outcrop` in `factory/land/src/valley.rs`). `game/forest.gd` plants about 12,000 pines in the same places on every computer. Four axe blows fell one for 6 timber. The woods keep off roads, rivers, the seven areas, and three open building grounds near the camp and quarry. `game/biomes.gd` divides the map into twelve biomes, which don't change its look yet.
>
> **Different from this plan for now:** the Under-Gorge Tunnel is already open, so nobody who falls into the vault is stuck. All four edges are steep rock walls.

**Related:** [Game Outline](game-outline.md) · [Art Style](art-style.md) · [The Goblin Quarry](quarry-test.md) · [ROADMAP](../ROADMAP.md) · [Decision 004: Dig Anywhere](decisions/004-dig-anywhere.md) · [M5 Progression](roadmap/m5-progression-and-blueprints.md) · [M5b Something Lurks Below](roadmap/m5b-something-lurks-below.md)

---

## 1. Purpose and Design Principles

Goblinworks takes place on **one hand-made valley map** that players can dig anywhere, replacing the prototype's three disconnected `200 m`-spaced sites (`yard`, `quarry`, `grove` in `game/geo.gd`). Every region, cliff, cave, and ore seam belongs to one continuous smooth-SDF landscape with clear natural edges and an unbreakable bottom ([Decision 004](decisions/004-dig-anywhere.md)).

This map plan follows four rules from the project's core documents:

1. **The quarry comes first, untouched by later risks.** The scored [M3 Goblin Quarry](quarry-test.md) sits at the heart of the map with its exact `12 m` cliff, exposed iron vein, fixed stream power takeoff, and zero creatures. Later regions and deep strata expand seamlessly around and beneath it without rebuilding the quarry twice.
2. **Every landmark teaches the next destination without map markers.** Climbing the `12 m` quarry rim puts all four outer regions in natural sightline or earshot: water flows downhill to the marsh, dark charcoal-grey coal and pale limestone stripe the mountain above, a hillside brook roars into the cavern sinkhole, and carved teal runes glint across the eastern gorge.
3. **Engineering solves distance and terrain — no invisible walls.** Players can scout any region on foot early, or dig toward it, but hauling bulk ore back across elevation drops, water, deep shafts, and gorges demands the machinery unlocked along the way (belts, hydraulic rams, steel rails, braided silk cables, runic relays, and `M6` haulers).
4. **Realistic medieval world, funny goblins ([Art Style](art-style.md)).** All terrain uses weathered natural rock, soil, gravel, grass, and timber under `Art.light()`'s warm late-afternoon sun (shining from the south-east toward the north-west, `rotation_degrees = (-42, 38, 0)`). Only carved runes (`rune_stone`) glow teal; only fire and hot metal (`embers`) glow orange. There are no neon mushrooms, plastic colors, or plain cube cliffs.

---

## 2. World Dimensions, Coordinates, and Technical Fit

Dimensions are aligned to the `8 × 8 × 8 m` SDF chunk grid (`SIDE = 16`, `STEP = 0.5 m` in `factory/land/src/lib.rs`) and sized directly from [`GW-003`](../trials/gw-003/README.md)'s `1 km` far-land measurement (`742,000` triangles, `15 MB` at coarse distance LOD):

| Property | Value | Notes |
| --- | --- | --- |
| **Total authored chunk grid** | **`1,024 × 1,024 m`** (`X, Z ∈ [-512, +512]`) | `128 × 128` chunks horizontally; matches `GW-003`'s `1 km` budget test |
| **Playable diggable core** | **`896 × 896 m`** (`X, Z ∈ [-448, +448]`) | `112 × 112` diggable chunks inside a `64 m` (`8`-chunk) locked border ring |
| **Vertical span** | **`224 m`** (`Y ∈ [-96, +128]`) | `28` chunks tall; open sky above `+128 m` |
| **Diggable vertical range** | **`Y ∈ [-88, +120]`** | `8 m` (`1`-chunk) locked bedrock slab from `Y = -96` to `Y = -88` |
| **Coordinate convention** | `+X` East, `-X` West, `+Y` Up, `-Z` North, `+Z` South | Matches Godot right-handed space and existing quarry orientation |
| **Origin `(0, 0, 0)`** | Center of **The Quarry** floor | Quarry's `12 m` cliff sits at `Z = -10 m`, facing south (`+Z`) into the low afternoon sun |
| **Goblin scale** | `1 unit = 1 m`; goblin is `1.3 m` tall (`1.15 m` eye height) | `180–350 m` between areas is a ~1-minute scout on foot, but too far to haul ore by hand |
| **Budget cut lever** | Shrink far-land LOD first, then voxel spacing, then awake creatures, then outer apron width ([Decision 004](decisions/004-dig-anywhere.md)) | If world size must ever shrink, the outer aprons tighten to `640 × 640 m` while preserving all five areas and sightlines |

*Note on the Free-Build Test Yard:* The unlimited-materials **Test Yard** ([Game Outline](game-outline.md)) remains a separate flat sandbox scene for risk-free experimentation. Inside the main world, a small flat **Foreman's Apron** just south-west of the quarry pit (`(-44, 0, +28)`) serves as a dry staging yard (and the proposed surface recovery camp for `M5b`) without overlapping the scored quarry fixture.

---

## 3. Overall Map Layout

### 3.1 Top-Down Plan (`X` West → East, `Z` North → South)

```text
                       NORTH EDGE: THE IRONBACK CRAGS (Z <= -448, Y +90..+124, locked)
         ┌───────────────────────────────────────────────────────────────────────────────────┐
         │  /\/\/\   HIGH SHEER QUARRY-ROCK MOUNTAIN SPINE (UNBREAKABLE)   /\/\/\            │
         │                                                                                   │
         │          [3] MOUNTAIN SEAM                      :         [5] RUINED WORKSHOP     │
         │          (-80, +48, -264)                       :         (+312, +24, -152)       │
         │          Coal & Limestone benches               :  SPLIT  Crag ruin + deep        │
         │          (Y +36..+64)                           :  GORGE  Crystal/Silver vault    │
  WEST   │               \  scree & switchback             : (50m W) (Y +24 down to -68)     │  EAST
  EDGE   │                \     east hillside brook ~~~\   :   |||       \                   │  EDGE
 Timber- │                 v                            \  :   |||        \  river exits     │  Great
  line   │       ┌───────────────────┐                   v :   |||         \                 │  Rift
  Scarp  │       │  Quarry Rim (+12) │  eastern plateau   \:   |||          v                │ (Chasm,
 (X <=   │       │  ===12m CLIFF===  │  (Y +8)             \   |||   ~~~~~~~~~~~~~~~~~~~~~>  │  X >=
 -448,   │       │  [1] THE QUARRY   │───────────┐          \ /      (river into mist)       │  +448,
 locked) │       │     (0, 0, 0)     │           v           v                               │ locked)
         │       │  Oak, Iron, Stone │    (o) ROARING SINK  /                                │
         │       └─────────┬─────────┘      (+160, +4, +88)/                                 │
         │       Foreman's │ stream               ||      /                                  │
         │       Apron     │ gully                ||     /                                   │
         │                 v               [4] FUNGAL CAVERN (subterranean)                  │
         │             creek drops         (+168, -42, +64)                                  │
         │              14m south          Spider Silk vaults (Y -36..-50)                   │
         │                 │                   /  Sunken Drain arch & dry ledge              │
         │                 v                  /   (+72, -13.5, +184) -> balcony (-20)        │
         │       [2] FLOODED MARSH           /                                               │
         │       (-40, -14, +240)  ─────────┘                                                │
         │       Copper galleries, Slime, Oil (Water Y = -14)                                │
         │                                                                                   │
         │  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~  │
         └───────────────────────────────────────────────────────────────────────────────────┘
                  SOUTH EDGE: THE DROWNED FEN & SUNKEN SHELF (Z >= +448, locked)
```

### 3.2 Vertical Cross-Section (West-South-West → East-North-East Schematic)

*Depth zones follow one rule everywhere — Cover Depth `D = surface_y(X, Z) - Y`, where `surface_y(X, Z)` is the highest untouched solid ground hit by a downward ray from the sky at `(X, Z)` (see §7.2): Zone 0 (`D < 16 m`), Zone 1 (`16 m <= D < 30 m`), Zone 2 (`30 m <= D < 60 m`), Zone 3 (`D >= 60 m`).*

```text
Y (m)
+128 ....................................... Sky ceiling .......................................
+100   [Ironback Crags - locked]
 +64      ___[3] Mountain Seam (Y +36..+64, Zone 0 benches)___
 +32     /   (16 <= D < 30m Zone 1 inside slope)              \                 [5] Ruined
 +12    /           __Quarry Rim (+12)__       \___Plateau (+8)___              Workshop (+24)
   0 ──/───────────/ [1] Quarry (0)     \─────────(o) Roaring Sink (+4, Zone 0) / (Zone 0 hall)
 -14  [2] Marsh   |  [SAFE M3 QUARRY]    |         ||  Sunken Drain   \  SPLIT /  Shaft (Zone 1:
 -20  (Water -14) |  (Zone 0, Y >= -18)  |  Balcony||  (Zone 0 entry   \ GORGE/   -6 < Y <= +8)
 -32  [Under-     |..Zone 1 (-30<Y<-18)..|  (Zone 1)||  -> Zone 1 -20)  \(-32)/   Mid Vault (Z2:
 -36   Galleries  |  Zone 2 (-60<Y<=-30) |  [Sunlit pool -36: Zone 0]       /     -36 < Y <= -6)
 -50   Zone 2)    |                      |  [4] FUNGAL CAVERN (-36..-50 Z2)/      Deep Rift (Z3:
 -64  ============|======================|===Z3====|==Under-Gorge (-64: Z2 center / Z3 flanks)==
 -74  ############|  ZONE 3: GREED FLOOR (D >= 60m — Richest Ore & Abyssal Rift) ###############
 -88  ██████████████████████████████████████████████████████████████████████████████████████████
 -96  BOTTOM BOUNDARY: DARK IRONSTONE BEDROCK (Y -96..-88, locked everywhere — unbreakable)
```

### 3.3 Why This Layout Works Geologically

One continuous watershed ties all five regions together so the valley reads as a real place:

- **Water flow:** Two surface feeders meet underground to carve the eastern karst and gorge:
  1. *West valley stream:* A mountain spring issues from the northern highlands, feeds the fixed stream power takeoff at **The Quarry**, tumbles south down a rocky creek bed (`14 m` drop) into the **Flooded Marsh** (`Y = -14 m`), and drains north-east out of the marsh through the **Sunken Drain** (`(+72, -13.5, +184)`) into the subterranean **Fungal Cavern**.
  2. *East hillside brook:* A second brisk brook runs off the eastern flank of the **Mountain Seam** across the eastern plateau and plunges straight down **The Roaring Sink** (`(+160, +4, +88)`) as a `~40 m` waterfall into the Fungal Cavern.
  3. *Outflow:* Both waters merge inside the Fungal Cavern into one noisy underground river, emerge into the bottom of the **Split Gorge** (`Y = -32 m`) below the **Ruined Workshop**, and rush east into the **Great Rift**.
- **Sun orientation:** `Art.light()` places the warm late-afternoon sun in the south-east (`+X, +Y, +Z`). Because the **Quarry cliff** and **Mountain Seam** face south/south-east, their rock beds, bays, and ore bands catch warm raking light with deep, readable shadows, while the **Ruined Workshop** crag catches dramatic rim light across the misty Split Gorge.
- **Distance pacing:** Neighboring areas sit `180–340 m` apart—close enough to scout in under a minute on foot and to keep landmarks recognizable through `Art.light()`'s subtle haze (`fog_density = 0.002`), yet far enough to make power belts (`15 m` per span), steel rail lines (`M5`), runic relays (`M5`), and wheeled haulers (`M6`) genuinely worthwhile.

---

## 4. World Edges and Bottom Boundary

In `factory/land/src/map.rs`, `locked()` currently locks cells beyond `±27 m` horizontally and `±15 m` vertically around each prototype site. For the one-world map (`M4`), `locked()` extends to the single valley envelope below, refusing every carve, fill, flatten, and grade tool outside it. Locked boundaries are never invisible walls or open void; every edge is a readable, natural barrier backed by coarse-LOD distant geometry beyond `±512 m`:

| Boundary | Exact Limit | Natural Barrier | Visual & Gameplay Behavior |
| --- | --- | --- | --- |
| **North Edge** | `Z <= -448 m` | **The Ironback Crags** — sheer, stepped dark mountain wall (`Y = +85` to `+124 m`) above the Mountain Seam | Too steep to climb; locked `quarry_rock` blocks prevent tunneling north out of the world. Distant peaks rise beyond `-512 m`. |
| **East Edge** | `X >= +448 m` | **The Great Rift** — plunging canyon beyond the Ruined Workshop crag (`Y = -88 m` floor lost in mist and rapids) | Sheer drop-off frames the eastern sky; locked chasm walls and outer cliff prevent bridging or tunneling past `+448 m`. |
| **South Edge** | `Z >= +448 m` | **The Drowned Fen & Sunken Shelf** — marsh basin slopes into deep open dark water (`Y = -14 m` surface over `-24 m` locked bedrock) | Goblins wade safely up to `~0.9 m` depth; deeper water turns them gently back to the bank (no drowning survival chore, per [Game Outline](game-outline.md)). Locked subsurface rock blocks tunneling south under the fen. |
| **West Edge** | `X <= -448 m` | **The Timberline Scarp & Collapsed Old Pass** — steep forested slope and ancient boulder slide framing the valley | Natural rock-and-root scarp with locked dig face; coarse-LOD oak ridges extend past `-512 m` to hide the edge of the world. |
| **Bottom Boundary** | `Y <= -88 m` (`-96..-88 m` slab) | **The Dark Ironstone Slab (Unbreakable Bedrock)** — continuous `8 m`-thick locked floor beneath the entire map | Deep slate-grey, close-jointed bedrock with dull metallic flecks (muted dark tone, never pure black). No tool or miner can cut below `Y = -88 m`, ensuring no player or cargo can ever fall out of the world. |

**Boundary Feedback Contract:** Whenever a pickaxe, Flatten/Grade brush, or automated miner hits a locked edge or bedrock cell, it emits a distinct ringing metallic clang, sparks, and a concise non-intrusive status hint (*"Bedrock — nothing cuts deeper"* or *"Valley wall — world edge"*). Weathering and crumb cleanup (`drop_crumbs`) treat locked cells as permanent anchors, so solid rims never flake into void seams.

---

## 5. The Five Key Areas

| # | Area | Tier | Center `(X, Y, Z)` | Footprint `(X × Z)` | Vertical Span | Primary Resources | Key Unlock | Bottleneck Solved |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1** | **The Quarry** | T1 (`M3`) | `(0, 0, 0)` | `128 × 128 m` (scored inner `54 × 54 m`) | `Y = 0` to `+12 m` | Oak, Iron Ore, Stone | Shafts, gears, winch, slat belts, starter miner/crusher/smelter | Hand mining & hauling baskets up a `12 m` cliff |
| **2** | **Flooded Marsh** | T2 (`M5`) | `(-40, -14, +240)` | `368 × 256 m` | `Y = -44` to `-6 m` (water `-14 m`) | Copper, Marsh Slime, Oil | **Hydraulic Ram** | Finicky timing & limited winch geometry |
| **3** | **Mountain Seam** | T3 (`M5`) | `(-80, +48, -264)` | `432 × 288 m` | `Y = +24` to `+72 m` | Coal, Limestone, deep Iron | **Steel, Heavy Gears, Rails**, modular processors | Torque stalls & long-distance bulk hauling |
| **4** | **Fungal Cavern** | T4 (`M5`) | `(+168, -42, +64)` | `224 × 256 m` | `Y = -58` to `-20 m` (main floor `-36..-50 m`; sinkhole lip `+4 m`) | Spider Silk, deep Ore | **Braided Heavy Cable** & Reinforced Drum | Basic rope rated-load limits in deep shafts |
| **5** | **Ruined Workshop** | T5 (`M5`) | `(+312, +24, -152)` | `192 × 216 m` | `Y = -68` to `+32 m` | Crystals, Silver | **Runic Relay** | Impractical mechanical linkages over gorges |

### 5.1 Area 1 · The Quarry (Tier 1 · M3 Starting Valley)

- **Role:** First playable loop ([The Goblin Quarry](quarry-test.md)), completely creature-free and playable solo or in co-op before visiting any other region.
- **Terrain & Features:**
  - Flat grass-and-gravel pit floor at `Y = 0 m` with an exposed reddish iron vein (`ore_ground`, matching `ORE_ZONE` in `game/geo.gd`).
  - A weathered `12 m` south-facing cliff at `Z = -10 m` rising to a level rim shelf at `Y = +12 m`, flanked by stepped rock shoulders on the east and west.
  - A fixed stream power takeoff (waterwheel slot) fed by a brisk hillside brook on the western shoulder; the water crosses the edge of the pit and exits south toward the marsh.
  - On the `+12 m` rim: the foreman's timber notice board (*"Get the iron up here. How is your problem."*), the empty brass-trimmed receiving chest, and a clear rim outlook over the entire valley.
  - Just south-west (`(-44, 0, +28)`): the **Foreman's Apron** — a flat staging area with oak copse, timber rack, and camp brazier (proposed surface recovery camp for `M5b`).
- **Scored M3 Mode Compatibility:** Within the `54 × 54 m` inner quarry zone (`X, Z ∈ [-27, +27]`), the scored fixture keeps its exact `60` accessible ore, `30` charcoal in the starter smelter, and `WorldLedger` conservation audit. Beyond that inner apron, wider natural iron pockets and oak stands support continued expansion into `M4`–`M6`. `SEAMS` in `game/geo.gd` lists the iron that never runs out: a lean seam south of the apron at half the pit's pace, and the deep iron below `Y = -18 m` at 1.5 times and below `-60 m` at twice. Its ore is counted apart (`drawn`), so the conservation audit still comes to `60`.
- **Palette ([Art Style](art-style.md)):** `grass`, `earth`, `gravel`, `quarry_rock`, `ore_ground`, `oak_beam`, `oak_planks`, `iron_ore`, `charcoal`.

### 5.2 Area 2 · Flooded Marsh & Flooded Gallery (Tier 2)

- **Role:** First expansion biome beyond the quarry, teaching construction over unstable/wet ground and introducing fluid-pressure linear actuators.
- **Terrain & Features:**
  - A wide sunken basin (`Y = -14 m` water surface) fed by the quarry's outflow stream. Shallow silt flats (`Y = -14.8` to `-14.2 m`) are wadeable by a `1.3 m` goblin, interspersed with dry tussock islands (`Y = -13` to `-11 m`), moss-dark boulders, and half-collapsed ancient goblin timber piers.
  - **Oil & Marsh Slime:** Dark oil seeps collect in rocky shale pockets along the western bank (`(-136, -12, +248)`); thick greenish-brown marsh slime pools gather around reed beds on the central islands (`(-48, -13.5, +232)`).
  - **The Flooded Gallery (`(+40, -14, +248)`):** On the marsh's eastern rock wall, three weathered mine arches sit at water level with dry stone ledges at `Y = -13.5 m`. Inside, dull verdigris-stained **copper veins** run along damp rock above the water, with richer copper seams continuing deeper eastward into under-galleries beneath the eastern plateau. Following [Art Style](art-style.md), the galleries have no unmotivated magic glow; they are lit by daylight reflections off the water and goblin torches/braziers (`embers`).
- **Engineering Challenge:** Soft water-level spans make simple ground belts awkward; players build pilings, timber causeways, hinged drawbridges, and bucket/tipper transfer docks. Crafting the **Hydraulic Ram** immediately pays off both here (heavy drawbridges across the marsh channels) and back at the quarry (clean stroke-controlled tippers and gates).
- **Palette ([Art Style](art-style.md)):** Wet-tinted `earth`, `gravel`, sedge-toned `grass`, damp `quarry_rock`, weathered `oak_beam`/`oak_board`, and verdigris-tinted `ore_ground` / `quarry_rock` for raw copper veins (`copper_plate` remains reserved for hammered rams, boilers, and pipes; new CC0 Poly Haven mud/slime/copper-ore scans may be added later via `art/textures/src/materials.rs`).

### 5.3 Area 3 · Mountain Seam (Tier 3)

- **Role:** High-altitude heavy-industry district where vertical gain and bulk tonnage expose starter timber torque limits and motivate steel, rails, modular processors, and `M6` vehicles.
- **Terrain & Features:**
  - Rises behind the quarry's `+12 m` rim in three broad, stepped natural mining benches at **`Y = +36 m`**, **`+48 m`**, and **`+64 m`**, carved into the flank of the northern Ironback Crags.
  - **Exposed Strata:** Thick horizontal seams of dark charcoal-grey **coal** (`Y = +44..+50 m`) and pale weathered **limestone** (`Y = +34..+42 m` and `+58..+64 m`) run cleanly across the sunlit cliff face, visible from the quarry rim `250 m` away.
  - **The Collapsed Adit (`(-96, +48, -280)`):** An old goblin tunnel mouth choked by a rockslide, with bent iron track spikes and a splintered wooden ore chute spilling grey scree down toward the foothills — hinting at rail haulage and pointing straight into deeper mountain seams.
- **Engineering Challenge:** Getting bulk coal and limestone down `36–52 m` of elevation (or smelting steel on-site and shipping ingots down) pushes players to grade switchback roads with Flatten/Grade, build multi-stage heavy lifts or inclined rail tramways, and experiment with **cam-driven drop hammers** vs. **powered crushing rollers** (`M5.2`). Slag produced by steel smelting doubles as fill stock for embankments and causeways.
- **Palette ([Art Style](art-style.md)):** Weathered `quarry_rock` (with pale limestone and dark charcoal-grey coal strata tints — no pure black, and `cut_stone` kept for dressed masonry), `gravel` scree aprons, rusted `iron_bar`/`iron_plate` remnants.

### 5.4 Area 4 · Fungal Cavern (Tier 4)

- **Role:** Subterranean deep-shaft milestone combining vertical heavy-load hoisting with the game's first sustained deep-creature territory (`M5b`).
- **Terrain & Features:**
  - A network of three interconnected natural karst chambers beneath the eastern plateau (`surface_y ≈ +8 m`), with main vaulted floors at **`Y = -36 m` to `-50 m`**, supported by massive damp rock pillars and threaded by the noisy underground river.
  - **The Roaring Sink (`(+160, +4, +88)`):** A `32 m`-wide collapsed sinkhole sitting in a shallow bowl on the eastern plateau. The eastern hillside brook tumbles over its mossy northern lip into a sunlit landing pool at `Y = -36 m`, sending up cool spray and a steady waterfall roar audible from `120 m` away. Because the lip, open shaft, and landing pool directly under the `32 m` sky opening have `D <= 0` (`surface_y = -36 m` on the sunlit pool floor), the rim, shaft descent, and sunlit pool are **Zone 0 (Safe Crust)**—giving players a natural daylight beachhead before stepping under the shaded `+8 m` plateau rock roof into **Zone 2**.
  - **The Sunken Drain (`(+72, -13.5, +184)`):** A natural water-carved karst arch on the north-east bank of the Flooded Marsh, with a walkable dry limestone ledge at `Y = -13.5 m` (`0.5 m` above the `Y = -14 m` water surface, `2.5 m` headroom) running beside a shallow `0.4 m`-deep marsh outflow channel (`Y = -14.4 m`). The dry gallery slopes gently down to an **Overlook Balcony at `(+112, -20, +136)`** (`~22 m` beneath the sloping plateau flank at `surface_y ≈ +2 m`), letting a `1.3 m` goblin walk in dry-shod to scout the main cavern below (`Y = -36..-50 m`) without wading past the `0.9 m` depth limit or waking creatures.
  - **Silk Groves (`(+184, -42, +48)` and `(+144, -48, +96)`):** Dense curtains of pale dusty **spider silk** (`spider_silk`) stretched between cavern pillars and towering layered shelf fungi on the main cavern floor (`44–58 m` below the `+8 m` plateau — squarely in **Zone 2**). Lower alcoves and sumps (`Y = -52` to `-58 m`, crossing into **Zone 3** at `D >= 60 m`) hold high-yield iron and copper pockets beside dark rock fissures.
- **Engineering Challenge:** The `40–58 m` drop from the surface plateau exceeds basic hemp rope's rated capacity under heavy ore/silk cages. Players first scout from the Sunken Drain balcony or lower light scouting lifts down the Roaring Sink, harvest silk to spin **Braided Heavy Cable** and build a **Reinforced Drum**, and fortify their shaft head against awakened cavern creatures.
- **Palette ([Art Style](art-style.md)):** Wet dark `quarry_rock`, `gravel` riverbeds, dusty off-white `spider_silk`, muted realistic fungi in bone, ochre, umber, and damp olive (strictly **no bioluminescence** — lit solely by sinkhole daylight shafts and player-placed orange `embers` braziers/lanterns).

### 5.5 Area 5 · Ruined Workshop (Tier 5)

- **Role:** Late-game engineering showcase across a dramatic chasm, rewarding mastery of bridging/cableways/deep tunneling with wireless runic control and inspectable master contraptions.
- **Terrain & Features:**
  - **The Split Gorge (`X ≈ +200` to `+248 m`):** A sheer `48–60 m`-wide, `50 m`-deep canyon slicing north-east between the eastern plateau and the Workshop Crag. The subterranean river emerges from the northern Fungal Cavern wall into the gorge floor (`Y = -32 m`) and rushes east toward the Great Rift.
  - **The Crag & Workshop Hall (`(+312, +24, -152)`):** A weathered medieval stone-and-timber hall crowning a flat-topped rock promontory. On the western rim of the crag sits a broken stone bridge abutment matching an opposite abutment on the plateau (`(+192, +18, -152)`). Inside the roofless hall stand salvageable, partially jammed goblin contraptions (a multi-stage cam crusher, a counterweighted gate, and a rusted relay tower) that players can inspect, repair, or capture as blueprints (`M5.4`).
  - **Carved Rune Archways:** Tall `cut_stone` pillars inlaid with weathered teal `rune_stone` glyphs frame the workshop's west gable and broken abutment—the only teal magic glow on the surface horizon.
  - **The Under-Crag Crystal & Silver Vault (`(+320, -6..-68, -152)`):** Beneath the workshop's timber trapdoor plunges a braced ancient shaft (`+24 m` down to `-6 m`) opening into mid galleries (`-36 m < Y <= -6 m`, **Zone 2**) and a deep fractured crystal-silver rift (`-68 m <= Y <= -36 m`, **Zone 3**) veined with **silver** and raw **crystal** seams beside deep Abyssal fissures.
- **Engineering Challenge:** First, cross the `50 m` Split Gorge (by heavy steel bridge, hydraulic drawbridge, braided-silk cableway, or deep under-gorge tunnel). Second, extract crystals and silver from the deep vault under active creature pressure. Third, manufacture **Runic Relays** to operate gates, hoists, and outpost switches across gorges without running impossible mechanical shafts.
- **Palette ([Art Style](art-style.md)):** `cut_stone`, `oak_beam`, `oak_planks`, `furnace_brick`, rusted `iron_plate`, tattered `canvas`, `brass` gauges, `rune_stone` (teal carved glow), and dark subterranean `quarry_rock` veined with pale crystal and bright metallic silver.

---

## 6. How Players Find and Navigate to Every Area

Navigation relies on **landmarks, sightlines, audio cues, geological trails, and progressive routes** rather than floating HUD waypoints.

### 6.1 The Rim Panorama (Immediate Orientation from M3)

The moment a player climbs to the `+12 m` Quarry Rim to inspect the receiving chest, all four outer regions present an unmistakable cue:

| Direction from Quarry Rim `(0, +12, -16)` | Distance | Visual / Audio Landmark | Region Revealed |
| --- | --- | --- | --- |
| **South (`+Z`)** | `~240 m` | Quarry creek cutting downhill into pale marsh mist, dark water glints, and half-sunk oak pilings | **Flooded Marsh** (T2) |
| **North / North-West (`-Z, -X`)** | `~260 m` | Sunlit terraced cliffs slashed with dark charcoal-grey coal and pale limestone bands; splintered wooden chute & scree fan | **Mountain Seam** (T3) |
| **East-South-East (`+X, +Z`)** | `~190 m` | Jagged sinkhole lip on the scrub plateau, rising mist wisps, and a steady underground waterfall roar | **Fungal Cavern** (T4) |
| **East-North-East (`+X, -Z`)** | `~340 m` | Tilted timber crane silhouette and faint teal `rune_stone` archways perched beyond the dark Split Gorge | **Ruined Workshop** (T5) |

### 6.2 Discovery Paths & Multi-Route Connectivity

```mermaid
flowchart LR
    Q["1. The Quarry (T1 · Y 0..+12)<br/>Start & M3 Goal"]
    M["2. Flooded Marsh (T2 · Y -14)<br/>Follow stream south"]
    S["3. Mountain Seam (T3 · Y +48)<br/>Climb scree / switchback north"]
    F["4. Fungal Cavern (T4 · Y -36..-50)<br/>Roaring Sink or Sunken Drain"]
    W["5. Ruined Workshop (T5 · Y +24 / -60)<br/>Cross Split Gorge or tunnel deep"]

    Q -->|"Stream gully (240 m, gentle -14 m)"| M
    Q -->|"Scree slope / graded road (260 m, +36 m)"| S
    Q -->|"East plateau trail (190 m) + 40 m shaft"| F
    M -->|"Sunken Drain dry ledge (+72, -13.5, +184) -> balcony (-20)"| F
    S -->|"High ridge road to Gorge Abutment"| W
    Q -->|"East plateau road to Gorge Abutment"| W
    F -.->|"Deep under-gorge tunnel (Y -64: Z3 flanks / Z2 center)"| W
```

1. **Quarry → Flooded Marsh (T1 → T2):**
   - *Primary route:* Follow the quarry's waterwheel stream south through a gentle rocky creek gully (`Z = +40` to `+140`, dropping `14 m` at `<= 10°` grade). No gear is required to walk there; timber beams and decks quickly turn muddy crossings into reliable cart/belt paths.
   - *Sightline cue:* Green oxidized copper streaks on the eastern marsh cliffs draw players straight to the Flooded Gallery arches.
2. **Quarry → Mountain Seam (T1/T2 → T3):**
   - *Primary route:* Leave the north-west corner of the quarry rim (`(-32, +12, -48)`) and follow the pale scree trail curving up the western foothills to the `+36 m` and `+48 m` benches. A natural `15°–18°` shoulder can be shaved with Flatten/Grade into a smooth `10°–12°` road for `M6` haulers or steel rail tracks.
   - *Alternative route:* Build a heavy vertical or inclined cliff lift straight up the face behind the quarry once T2 hydraulics or T3 steel torque are available.
3. **Marsh & Quarry → Fungal Cavern (T2/T3 → T4):**
   - *Scout route (safe on-foot peek):* Walk along the north-east marsh bank onto the dry limestone ledge of the **Sunken Drain** (`(+72, -13.5, +184)`, `0.5 m` above water level), descending dry-shod to the **Overlook Balcony** (`(+112, -20, +136)`). The balcony sits in **Zone 1 (Tremor Band)** (`D ≈ 22 m`): quiet scouting on foot triggers atmospheric cave ambience and faint distant tells without waking creatures, giving a clear view down into the silk-draped main cavern (`Y = -36..-50 m`, **Zone 2**).
   - *Direct surface route:* Walk east across the scrub plateau from the Quarry Rim (`Y = +8 m`) toward the waterfall roar at **The Roaring Sink** (`(+160, +4, +88)`). The sunlit rim, open shaft, and `32 m`-wide sunlit landing pool (`Y = -36 m`, `D = 0`) are **Zone 0 (Safe Crust)**; players can safely build a cantilevered winch collar over the sinkhole lip and land a scouting lift in daylight before stepping under the shaded cavern ceiling into **Zone 2**, or sink a vertical mine shaft anywhere across the eastern plateau directly into the cavern roof.
4. **Valley → Ruined Workshop (T3/T4 → T5):**
   - Players have **three distinct engineering routes** across the `50 m`-wide Split Gorge:
     - *Bridge Route:* Construct a heavy steel-truss or hydraulic drawbridge between the matching ruined stone abutments at `(+192, +18, -152)` and `(+244, +20, -152)`.
     - *Cableway Route:* Anchor a T4 braided spider-silk cable hoist from the high eastern shoulder of the Mountain Seam (`(+128, +42, -216)`) spanning down to the workshop's crane terrace.
     - *Under-Gorge Tunnel Route:* Dig north-east from the deep Fungal Cavern at `Y = -64 m` beneath the Split Gorge (`surface_y = -32 m`) and bore upward into the Under-Crag Crystal Vault—avoiding the surface span at the cost of tunneling through **Zone 3** beneath the `+8 m` plateau (`D = 72 m`) and `+24 m` Workshop Crag (`D = 88 m`), and **Zone 2** beneath the `48 m`-wide open gorge floor (`D = 32 m`).
5. **Co-op & `M6` Vehicle Logistics Loop:**
   - A continuous low-grade valley floor corridor (`<= 14°` natural slopes before grading) links the **Foreman's Apron**, **Quarry Rim**, **Flooded Marsh West Bank**, **Mountain Seam Foothill Depot**, and **West Gorge Abutment**, giving player-built `M6` wheeled haulers and outpost docking stations clean overland circuits between streamed chunks.

---

## 7. Deep Digging and Creature Wake Zones

*"Shallow digging is safe. Digging deep wakes creatures. ... Depth is the greed in the title: better ore, more danger."* — [Game Outline](game-outline.md), [M5b](roadmap/m5b-something-lurks-below.md).

### 7.1 Safety Guarantees and Pending `M5b` Rules

- **M3 Quarry Safe Envelope (Decided):** Inside `X ∈ [-64, +64]`, `Z ∈ [-64, +64]`, `Y >= -18 m`, creature waking is **permanently disabled**. Players can carve ramps, shafts, smelter pads, and basements anywhere in the quarry without ever facing an attack during `M3` or normal surface play.
- **No Surface Raids (Decided):** Shallow crust (`D < 16 m`) and all sunlit surface areas (including the Roaring Sink rim) are safe. Creatures belong strictly to the deep; they halt at daylight thresholds and surface shaft collars rather than raiding surface factories ([Game Outline](game-outline.md)).
- **Repairable Damage & Conserved Cargo (Decided):** Awakened creatures jam gears, loosen beams, and block lifts (using the standard `Stalled` / `Blocked` cues in [Decision 002](decisions/002-building-and-parts.md)), but never permanently erase parts or destroy cargo (`WorldLedger` totals stay conserved across combat, save, and reload).
- **Proposed `M5b` Rules (Not Yet Locked):** Per [`m5b-something-lurks-below.md`](roadmap/m5b-something-lurks-below.md), machine/digging noise as an additional wake trigger and camp recovery when beaten (waking at the nearest surface camp such as the Foreman's Apron with carried items intact, or earlier revival by a friend) are still listed as **proposed** until `M5b` begins. This map plan reserves the Foreman's Apron and noise-scaled wake thresholds so those proposals plug in cleanly if approved.

### 7.2 Depth Strata and Unified Wake Rule

Everywhere on the map uses **one single depth metric** — **Cover Depth `D = surface_y(X, Z) - Y`** — combined with the proposed local excavation/machinery noise buildup:

- **How `surface_y(X, Z)` is defined (including open voids):** `surface_y(X, Z)` is the `Y` height of the **highest untouched solid ground hit by a vertical ray downward from the sky (`Y = +128 m`)** at `(X, Z)`.
  - In open air above that hit, `D <= 0` (**Zone 0**).
  - Inside open sky-lit voids — the `32 m`-wide **Roaring Sink** shaft (`surface_y = -36 m` on the sunlit landing pool) and the **Split Gorge** (`surface_y = -32 m` on the riverbed) — the ray passes straight to the sunlit floor, so the open shaft/gorge air and sunlit pool floor are **Zone 0**, while stepping horizontally under an overhanging cliff or plateau roof immediately raises `surface_y(X, Z)` to that roof (`+8 m` on the plateau, `+24 m` on the Workshop Crag).
  - All zone thresholds are half-open (`D < 16`, `16 <= D < 30`, `30 <= D < 60`, `D >= 60`) so every elevation belongs to exactly one zone.

| Zone | Unified Depth Rule (`D = surface_y - Y`) | Where It Appears on the Map | Wake Behavior & Warning | Resources Tempting Players Down |
| --- | --- | --- | --- | --- |
| **Zone 0 · Safe Crust** | **`D < 16 m`** (including all open-sky space `D <= 0`), plus the **M3 Quarry Safe Envelope** (`X, Z ∈ [-64, +64]`, `Y >= -18 m`) | Entire surface valley, Quarry pit & rim (`Y >= -18 m`), **Roaring Sink rim, open shaft & sunlit landing pool (`Y = -36 m`)**, **Split Gorge riverbed (`Y = -32 m`)**, Marsh banks & shallow Flooded Gallery arches (`D < 16 m`), Mountain Seam open benches, Sunken Drain entrance (`+72, -13.5, +184`), Workshop surface hall & upper shaft collar (`Y > +8 m`) | **Never wakes creatures.** Safe for grading roads, foundations, shallow basements, hoist collars, sunlit landing pools, and M3 tests. | Surface iron, oak, stone, marsh slime/oil, shallow gallery copper, upper coal & limestone benches |
| **Zone 1 · Tremor Band** | **`16 m <= D < 30 m`** *(outside M3 Quarry safe envelope)* | Under-quarry (`-30 m < Y < -18 m`), Flooded Gallery back-tunnels under the `+8 m` plateau (`-22 m < Y <= -8 m`), Mountain Seam drifts `16 <= D < 30 m` inside rock, **Sunken Drain Overlook Balcony** (`Y = -20 m`, `D ≈ 22 m`), shaded side tunnels `16 <= D < 30 m` into the Roaring Sink wall, Workshop upper shaft (`-6 m < Y <= +8 m`) | **Warning buffer.** Quiet scouting on foot never wakes creatures. Digging or loud machines trigger environmental tells (ceiling dust trickle, pebble drops, low scrapes, shaking lamps); only sustained heavy noise or breaching a marked fissure wakes a lone scout. | Extended iron veins, deeper copper shoots, thicker coal beds |
| **Zone 2 · Active Deep Strata** | **`30 m <= D < 60 m`** | **Fungal Cavern** shaded main floor & Silk Groves under the `+8 m` plateau (`-52 m < Y <= -22 m`; main floor `-36..-50 m`, `D = 44..58 m`), **Flooded Under-Galleries** (`-44 m <= Y <= -22 m` under `+8 m` plateau; `-74 m < Y <= -44 m` under `-14 m` marsh), **Deep Mountain Core** (`30 <= D < 60 m`), **Workshop Mid Vault** (`-36 m < Y <= -6 m`), **Under-Gorge Tunnel center span** beneath the `-32 m` gorge floor (`Y = -64 m`, `D = 32 m`), and deep Quarry shafts (`-60 m < Y <= -30 m`) | **Active creature territory.** Digging, powered miners, and loud processors (especially cam-driven drop hammers) build wake pressure. A `10–15 s` warning window (falling dust, resonant growls, rattling gauges) precedes emergence so players can drop hinged gates, trigger traps, or ready hand weapons. | Spider silk nests, high-density copper/iron roots, dense coal, upper silver seams |
| **Zone 3 · The Greed Floor** | **`D >= 60 m`** down to locked bedrock at `Y = -88 m` | Continuous deep seam above the Dark Ironstone Slab wherever `surface_y >= -28 m` — **Quarry Deep Motherlode** (`-88 m <= Y <= -60 m`), **Marsh Deep Bedrock Seam** (`-88 m <= Y <= -74 m`), **Mountain Deep Roots** (`D >= 60 m`), **Abyssal Cavern Floor & Sumps** (`-88 m <= Y <= -52 m` under `+8 m` plateau), **Under-Gorge Tunnel approaches** (`Y = -64 m` beneath `+8 m` plateau, `D = 72 m`, and beneath `+24 m` crag, `D = 88 m`), and **Workshop Crystal-Silver Rift** (`-88 m <= Y <= -36 m` under `+24 m` crag). *(Directly beneath the `-32 m` Split Gorge riverbed and `-36 m` sunlit Roaring Sink pool, bedrock is reached at `D = 56 m` / `52 m`, so those open-void centerlines top out in Zone 2.)* | **High wake sensitivity.** Both carving and running noisy automated haulage quickly alert tougher deep creatures. Demands deliberate engineered choke points (winch-dropped iron gates, hydraulic ram barriers, guarded hoist shafts) and co-op defense. | Richest iron motherlodes, pure crystal clusters, high-yield silver veins |

### 7.3 How Danger Zones Relate to the Five Areas

1. **The Quarry's Hidden Temptation ("Greed Below"):** The quarry floor (`surface_y = 0 m`) and rim (`+12 m`) are completely safe for `Y >= -18 m`. Later in the game, players who sink a shaft beneath their starter pit enter Zone 1 tremors at `-30 m < Y < -18 m` (`18 < D < 30 m`), Zone 2 iron roots at `-60 m < Y <= -30 m` (`30 <= D < 60 m`), and a Zone 3 iron motherlode at `-88 m <= Y <= -60 m` (`60 <= D <= 88 m`)—turning their own starting pit into a vertical engineering-and-defense challenge whenever *they* choose to dig deeper.
2. **Flooded Marsh Under-Galleries:** Surface marsh gathering (`D = 0`) and front copper arches (`D < 16 m`) stay in Zone 0. Following veins eastward under the `+8 m` plateau enters Zone 1 (`-22 m < Y <= -8 m`, `16 <= D < 30 m`) and then Zone 2 under-galleries (`-44 m <= Y <= -22 m`, `30 <= D <= 52 m`), while digging straight beneath the `-14 m` marsh floor enters Zone 1 at `-44 m < Y <= -30 m`, Zone 2 at `-74 m < Y <= -44 m`, and Zone 3 at `-88 m <= Y <= -74 m`.
3. **Mountain Seam Deep Core:** All three open mining benches (`Y = +36, +48, +64 m`) are Zone 0 (`D < 16 m`) for open-pit coal and limestone quarrying. Driving drifts `16 <= D < 30 m` beneath the mountain overburden enters Zone 1, `30 <= D < 60 m` enters Zone 2 deep seams, and `D >= 60 m` enters Zone 3 deep roots.
4. **Fungal Cavern (Safe Sunlit Sink & Scout Balcony → Zone 2 Shaded Vaults):** The open **Roaring Sink** rim (`(+160, +4, +88)`), open shaft, and `32 m`-wide sunlit landing pool (`Y = -36 m`, `surface_y = -36 m`, `D = 0`) are Zone 0 safe for hoist collars and lift landings. The walkable **Sunken Drain** entrance (`(+72, -13.5, +184)`, `D < 16 m`) is Zone 0, leading to the **Overlook Balcony** (`Y = -20 m`, `D ≈ 22 m`) in Zone 1, where players can scout quietly without waking anything. Stepping out of the sunlit pool—or descending from the balcony—under the shaded `+8 m` plateau rock roof onto the main cavern floor and Silk Groves (`Y = -36..-50 m`, `D = 44..58 m`) places players squarely in Zone 2, with deeper sumps (`-58 m <= Y <= -52 m`, `D = 60..66 m`) crossing into Zone 3.
5. **Ruined Workshop Vault (Safe Surface Ruin → Zone 2/3 Climax):** The surface ruin (`Y = +24 m`, `D = 0`) and upper shaft collar (`Y > +8 m`) are Zone 0 safe to explore and blueprint once crossed. Descending the workshop shaft crosses Zone 1 (`-6 m < Y <= +8 m`, `16 <= D < 30 m`), Zone 2 (`-36 m < Y <= -6 m`, `30 <= D < 60 m`), and the rich Zone 3 Crystal-Silver Rift (`-88 m <= Y <= -36 m`, `60 <= D <= 112 m`). Approaching instead via the `Y = -64 m` Under-Gorge Tunnel passes through Zone 3 under the plateau (`D = 72 m`), Zone 2 under the open `-32 m` gorge floor (`D = 32 m`), and Zone 3 again under the Workshop Crag (`D = 88 m`).

### 7.4 Authored Fissure Pockets (Supporting Both `M5b` Pathfinding and Fallback)

Every Zone 2 and Zone 3 pocket includes authored dark crack/fissure recesses along natural cavern walls and deep rock strata. Under the primary `M5b.1` (`GW-006`) design, creatures emerge from nearby fissures and navigate player-carved tunnels toward noise sources. If the [`M5b` fallback](roadmap/m5b-something-lurks-below.md) is needed (*"let creatures come out of the rock at set spots near the players instead of walking long distances"*), these same pre-placed fissure pockets serve as deterministic emergence points without redesigning the map.

---

## 8. Implementation Alignment and Phased Rollout

To stay consistent with [`AGENTS.md`](../AGENTS.md), [`ROADMAP.md`](../ROADMAP.md), and the existing Rust/GDScript split (`factory/land` + `game/geo.gd`), the map rolls out in stages without building any ground twice:

1. **Authoring format (`M3` → `M4`):**
   - Untouched terrain starts from overlapping solid `Block`s evaluated in plain arithmetic in `factory/land/src/map.rs` so Windows and Linux peers generate identical SDF chunks. Supporting natural underground spaces (the Fungal Cavern chambers, Flooded Gallery arches, and Split Gorge) will require a planned format extension to `factory/land/src/map.rs` adding subtractive/negative carve volumes alongside the existing solid blocks.
   - Only modified chunks are stored in saves and replicated over `ENetMultiplayerPeer` ([Decision 004](decisions/004-dig-anywhere.md)).
2. **Material reuse and CC0 sourcing (`docs/art-style.md`):**
   - Start with the existing materials defined in [`art/textures/src/materials.rs`](../art/textures/src/materials.rs) and [`docs/art-style.md`](art-style.md): CC0 Poly Haven scan-backed materials listed in [`game/art/textures/SOURCES.txt`](../game/art/textures/SOURCES.txt) (`grass`, `earth`, `gravel`, `quarry_rock`, `ore_ground`, `iron_ore`, `charcoal`, `cut_stone`, `furnace_brick`, `oak_beam`, `oak_board`, `oak_planks`, `iron_plate`, `iron_bar`, `iron_ingot`, `copper_plate` via the `rust` scan, `leather`, `canvas`) plus our painted materials (`oak_end`, `brass`, `embers`, `rope`, `spider_silk`, `rune_stone`).
   - Any new regional surface scans needed later (for example, wet marsh mud, pale limestone, coal strata, or shelf-fungus bark) must use CC0 sources (such as Poly Haven), be logged in `game/art/textures/SOURCES.txt`, and be generated via `art/textures/src/materials.rs`.
3. **Milestone rollout order:**
   - **`M3` (Quarry with a Friend):** Author the Quarry core `(0, 0, 0)` on the canonical world coordinates with `12 m` cliff, `60` ore fixture, and locked boundary test; keep outer regions as distant landmark silhouettes.
   - **`M4` (Dig Anywhere, Together):** Turn on `8 m` chunk streaming across the full `896 × 896 m` playable basin, coarse distant LOD, locked world edges, and `Y = -88 m` bedrock slab.
   - **`M5` (Expansion & Blueprints):** Populate Regions 2–5 one bottleneck at a time (Flooded Marsh → Mountain Seam → Fungal Cavern → Ruined Workshop) along with their regional resources and ruined contraptions.
   - **`M5b` (Something Lurks Below):** Enable Zone 1 tremor warnings and Zone 2/3 creature waking and fissure emergence, keeping Zone 0 and the M3 Quarry envelope strictly safe.
   - **`M6` (Factory on Wheels):** Verify low-grade valley haulage corridors and outpost docking pads between Quarry, Marsh, Mountain Seam, and West Gorge Abutment.
