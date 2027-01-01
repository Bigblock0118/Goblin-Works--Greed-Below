# Goblinworks · One-World Map Plan

**Status:** Design plan (authoring guide for `M3`–`M6`)
**Related:** [Game Outline](game-outline.md) · [Art Style](art-style.md) · [The Goblin Quarry](quarry-test.md) · [ROADMAP](../ROADMAP.md) · [Decision 004: Dig Anywhere](decisions/004-dig-anywhere.md) · [M5 Progression](roadmap/m5-progression-and-blueprints.md) · [M5b Something Lurks Below](roadmap/m5b-something-lurks-below.md)

---

## 1. Purpose and Design Principles

Goblinworks takes place on **one hand-made valley map** that players can dig anywhere, replacing the prototype's three disconnected `200 m`-spaced sites (`yard`, `quarry`, `grove` in `game/geo.gd`). Every region, cliff, cave, and ore seam belongs to one continuous smooth-SDF landscape with clear natural edges and an unbreakable bottom ([Decision 004](decisions/004-dig-anywhere.md)).

This map plan follows four rules from the project's core documents:

1. **The quarry comes first, untouched by later risks.** The scored [M3 Goblin Quarry](quarry-test.md) sits at the heart of the map with its exact `12 m` cliff, exposed iron vein, fixed stream power takeoff, and zero creatures. Later regions and deep strata expand seamlessly around and beneath it without rebuilding the quarry twice.
2. **Every landmark teaches the next destination without map markers.** Climbing the `12 m` quarry rim puts all four outer regions in natural sightline or earshot: water flows downhill to the marsh, dark coal and pale limestone stripe the mountain above, an underground river roars into the cavern sinkhole, and carved teal runes glint across the eastern gorge.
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
| **Goblin scale** | `1 unit = 1 m`; goblin is `1.3 m` tall (`1.15 m` eye height) | `220–350 m` between areas is a ~1-minute scout on foot, but too far to haul ore by hand |
| **Budget cut lever** | Shrink far-land LOD first, then voxel spacing, then awake creatures, then outer apron width ([Decision 004](decisions/004-dig-anywhere.md)) | If world size must ever shrink, the outer aprons tighten to `640 × 640 m` while preserving all five areas and sightlines |

*Note on the Free-Build Test Yard:* The unlimited-materials **Test Yard** ([Game Outline](game-outline.md)) remains a separate flat sandbox scene for risk-free experimentation. Inside the main world, a small flat **Foreman's Apron** just south-west of the quarry pit (`(-44, 0, +28)`) serves as a dry staging yard and surface recovery camp without overlapping the scored quarry fixture.

---

## 3. Overall Map Layout

### 3.1 Top-Down Plan (`X` West → East, `Z` North → South)

```text
                       NORTH EDGE: THE IRONBACK CRAGS (Z <= -448, Y +90..+124, locked)
         ┌───────────────────────────────────────────────────────────────────────────────────┐
         │  /\/\/\   HIGH SHEER BASALT & GRANITE SPINE (UNBREAKABLE)   /\/\/\                │
         │                                                                                   │
         │          [3] MOUNTAIN SEAM                      :         [5] RUINED WORKSHOP     │
         │          (-80, +48, -264)                       :         (+312, +24, -152)       │
         │          Coal & Limestone benches               :  SPLIT  Crag ruin + deep        │
         │          (Y +36..+64)                           :  GORGE  Crystal/Silver vault    │
  WEST   │               \  scree & switchback             : (50m W) (Y +24 down to -68)     │  EAST
  EDGE   │                \                                :   |||       \                   │  EDGE
 Timber- │                 v                               :   |||        \  river exits     │  Great
  line   │       ┌───────────────────┐                     :   |||         \                 │  Rift
  Scarp  │       │  Quarry Rim (+12) │                     :   |||          v                │ (Chasm,
 (X <=   │       │  ===12m CLIFF===  │  eastern scrub      :   |||   ~~~~~~~~~~~~~~~~~~~~~>  │  X >=
 -448,   │       │  [1] THE QUARRY   │  plateau (Y +6..+10)   /       (river into mist)      │  +448,
 locked) │       │     (0, 0, 0)     │───────────┐           /                               │ locked)
         │       │  Oak, Iron, Stone │           v          /                                │
         │       └─────────┬─────────┘    (o) ROARING SINK /                                 │
         │       Foreman's │ stream           (+160, 0, +88)                                 │
         │       Apron     │ gully               ||                                          │
         │                 v               [4] FUNGAL CAVERN  (subterranean)                 │
         │             creek drops         (+168, -38, +64)                                  │
         │              14m south          Spider Silk vaults (Y -18..-58)                   │
         │                 │                   /  Sunken Drain tunnel                        │
         │                 v                  /   (+72, -16, +184)                           │
         │       [2] FLOODED MARSH           /                                               │
         │       (-40, -14, +240)  <────────┘                                                │
         │       Copper galleries, Slime, Oil (Water Y = -14)                                │
         │                                                                                   │
         │  ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~  │
         └───────────────────────────────────────────────────────────────────────────────────┘
                  SOUTH EDGE: THE DROWNED FEN & SUNKEN SHELF (Z >= +448, locked)
```

### 3.2 Vertical Cross-Section (West-South-West → East-North-East Schematic)

```text
Y (m)
+128 ....................................... Sky ceiling .......................................
+100   [Ironback Crags - locked]
 +64      ___[3] Mountain Seam (Y +36..+64)___
 +32     /   (Coal & Limestone beds)          \                                  [5] Ruined
 +12    /           __Quarry Rim (+12)__       \___Plateau (+8)___              Workshop (+24)
   0 ──/───────────/ [1] Quarry (0)     \─────────(o) Roaring Sink\     SPLIT   /  (Rune arch)
 -14  [2] Marsh   |  [SAFE M3 QUARRY]    |         ||  (Zone 1)    \    GORGE  /     ||
 -26  (Water -14) |  (No creatures >=-18)|   ======||===============\  (Y -32)/      ||
 -40  [Under-     |..Zone 1 Tremor Band..|  [4] FUNGAL CAVERN        \_______/  Deep Vault
 -56   Galleries] |  Zone 2 Active Deep  |  (Spider Silk, Zone 2)               (Silver/Crystal)
 -72  ============|======================|===================================== (Zone 3) =======
 -88  ############|  ZONE 3: GREED FLOOR (Richest Ore & Abyssal Rift)          |################
 -96  ██████████████████████████████████████████████████████████████████████████████████████████
      BOTTOM BOUNDARY: BLACK IRONSTONE BEDROCK (Y -96..-88, locked everywhere — unbreakable)
```

### 3.3 Why This Layout Works Geologically

One continuous watershed ties all five regions together so the valley reads as a real place:

- **Water flow:** A mountain spring issues from the northern highlands, feeds the fixed stream power takeoff at **The Quarry**, tumbles south down a rocky creek bed (`14 m` drop) into the **Flooded Marsh**, drains eastward through the karst **Sunken Drain** and **Roaring Sink** into the subterranean **Fungal Cavern**, and bursts out into the bottom of the **Split Gorge** below the **Ruined Workshop**, rushing east into the **Great Rift**.
- **Sun orientation:** `Art.light()` places the warm late-afternoon sun in the south-east (`+X, +Y, +Z`). Because the **Quarry cliff** and **Mountain Seam** face south/south-east, their rock beds, bays, and ore bands catch warm raking light with deep, readable shadows, while the **Ruined Workshop** crag catches dramatic rim light across the misty Split Gorge.
- **Distance pacing:** Neighboring areas sit `220–340 m` apart—close enough to scout in under a minute on foot and to keep landmarks recognizable through `Art.light()`'s subtle haze (`fog_density = 0.002`), yet far enough to make power belts (`15 m` per span), steel rail lines (`M5`), runic relays (`M5`), and wheeled haulers (`M6`) genuinely worthwhile.

---

## 4. World Edges and Bottom Boundary

In `factory/land/src/map.rs`, cells outside the diggable envelope return `locked == true`, refusing every carve, fill, flatten, and grade tool. On the one-world map, locked boundaries are never invisible walls or open void; every edge is a readable, natural barrier backed by coarse-LOD distant geometry beyond `±512 m`:

| Boundary | Exact Limit | Natural Barrier | Visual & Gameplay Behavior |
| --- | --- | --- | --- |
| **North Edge** | `Z <= -448 m` | **The Ironback Crags** — sheer, stepped dark mountain wall (`Y = +85` to `+124 m`) above the Mountain Seam | Too steep to climb; locked `quarry_rock` blocks prevent tunneling north out of the world. Distant peaks rise beyond `-512 m`. |
| **East Edge** | `X >= +448 m` | **The Great Rift** — plunging canyon beyond the Ruined Workshop crag (`Y = -88 m` floor lost in mist and rapids) | Sheer drop-off frames the eastern sky; locked chasm walls and outer cliff prevent bridging or tunneling past `+448 m`. |
| **South Edge** | `Z >= +448 m` | **The Drowned Fen & Sunken Shelf** — marsh basin slopes into deep open dark water (`Y = -14 m` surface over `-24 m` locked bedrock) | Goblins wade safely up to `~0.9 m` depth; deeper water turns them gently back to the bank (no drowning survival chore, per [Game Outline](game-outline.md)). Locked subsurface rock blocks tunneling south under the fen. |
| **West Edge** | `X <= -448 m` | **The Timberline Scarp & Collapsed Old Pass** — steep forested slope and ancient boulder slide framing the valley | Natural rock-and-root scarp with locked dig face; coarse-LOD oak ridges extend past `-512 m` to hide the edge of the world. |
| **Bottom Boundary** | `Y <= -88 m` (`-96..-88 m` slab) | **The Black Ironstone Slab (Unbreakable Bedrock)** — continuous `8 m`-thick locked floor beneath the entire map | Dark, close-jointed bedrock with faint metallic veins. No tool or miner can cut below `Y = -88 m`, ensuring no player or cargo can ever fall out of the world. |

**Boundary Feedback Contract:** Whenever a pickaxe, Flatten/Grade brush, or automated miner hits a locked edge or bedrock cell, it emits a distinct ringing metallic clang, sparks, and a concise non-intrusive status hint (*"Bedrock — nothing cuts deeper"* or *"Valley wall — world edge"*). Weathering and crumb cleanup (`drop_crumbs`) treat locked cells as permanent anchors, so solid rims never flake into void seams.

---

## 5. The Five Key Areas

| # | Area | Tier | Center `(X, Y, Z)` | Footprint `(X × Z)` | Vertical Span | Primary Resources | Key Unlock | Bottleneck Solved |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1** | **The Quarry** | T1 (`M3`) | `(0, 0, 0)` | `128 × 128 m` (scored inner `54 × 54 m`) | `Y = 0` to `+12 m` | Oak, Iron Ore, Stone | Shafts, gears, winch, slat belts, starter miner/crusher/smelter | Hand mining & hauling baskets up a `12 m` cliff |
| **2** | **Flooded Marsh** | T2 (`M5`) | `(-40, -14, +240)` | `368 × 256 m` | `Y = -32` to `-6 m` (water `-14 m`) | Copper, Marsh Slime, Oil | **Hydraulic Ram** | Finicky timing & limited winch geometry |
| **3** | **Mountain Seam** | T3 (`M5`) | `(-80, +48, -264)` | `432 × 288 m` | `Y = +24` to `+72 m` | Coal, Limestone, deep Iron | **Steel, Heavy Gears, Rails**, modular processors | Torque stalls & long-distance bulk hauling |
| **4** | **Fungal Cavern** | T4 (`M5`) | `(+168, -38, +64)` | `224 × 256 m` | `Y = -58` to `-18 m` (sinkhole to `0 m`) | Spider Silk, deep Ore | **Braided Heavy Cable** & Reinforced Drum | Basic rope rated-load limits in deep shafts |
| **5** | **Ruined Workshop** | T5 (`M5`) | `(+312, +24, -152)` | `192 × 216 m` | `Y = -68` to `+32 m` | Crystals, Silver | **Runic Relay** | Impractical mechanical linkages over gorges |

### 5.1 Area 1 · The Quarry (Tier 1 · M3 Starting Valley)

- **Role:** First playable loop ([The Goblin Quarry](quarry-test.md)), completely creature-free and playable solo or in co-op before visiting any other region.
- **Terrain & Features:**
  - Flat grass-and-gravel pit floor at `Y = 0 m` with an exposed reddish iron vein (`ore_ground`, matching `ORE_ZONE` in `game/geo.gd`).
  - A weathered `12 m` south-facing cliff at `Z = -10 m` rising to a level rim shelf at `Y = +12 m`, flanked by stepped rock shoulders on the east and west.
  - A fixed stream power takeoff (waterwheel slot) fed by a brisk hillside brook on the western shoulder; the water crosses the edge of the pit and exits south toward the marsh.
  - On the `+12 m` rim: the foreman's timber notice board (*"Get the iron up here. How is your problem."*), the empty brass-trimmed receiving chest, and a clear rim outlook over the entire valley.
  - Just south-west (`(-44, 0, +28)`): the **Foreman's Apron** — a flat staging area with oak copse, timber rack, and camp brazier (doubles as the surface recovery camp for `M5b`).
- **Scored M3 Mode Compatibility:** Within the `54 × 54 m` inner quarry zone (`X, Z ∈ [-27, +27]`), the scored fixture keeps its exact `60` accessible ore, `30` charcoal in the starter smelter, and `WorldLedger` conservation audit. Beyond that inner apron, wider natural iron pockets and oak stands support continued expansion into `M4`–`M6`.
- **Palette ([Art Style](art-style.md)):** `grass`, `earth`, `gravel`, `quarry_rock`, `ore_ground`, `oak_beam`, `oak_planks`, `iron_ore`, `charcoal`.

### 5.2 Area 2 · Flooded Marsh & Flooded Gallery (Tier 2)

- **Role:** First expansion biome beyond the quarry, teaching construction over unstable/wet ground and introducing fluid-pressure linear actuators.
- **Terrain & Features:**
  - A wide sunken basin (`Y = -14 m` water surface) fed by the quarry's outflow stream. Shallow silt flats (`Y = -14.8` to `-14.2 m`) are wadeable by a `1.3 m` goblin, interspersed with dry tussock islands (`Y = -13` to `-11 m`), moss-dark boulders, and half-collapsed ancient goblin timber piers.
  - **Oil & Marsh Slime:** Dark oil seeps collect in rocky shale pockets along the western bank (`(-136, -12, +248)`); thick greenish-brown marsh slime pools gather around reed beds on the central islands (`(-48, -13.5, +232)`).
  - **The Flooded Gallery (`(+40, -14, +248)`):** On the marsh's eastern rock wall, three weathered mine arches sit half-submerged at water level. Inside, green-stained oxidized **copper veins** run along damp ledges above the water, with richer copper seams continuing deeper into submerged under-galleries (`Y = -20` to `-32 m`).
- **Engineering Challenge:** Soft water-level spans make simple ground belts awkward; players build pilings, timber causeways, hinged drawbridges, and bucket/tipper transfer docks. Crafting the **Hydraulic Ram** immediately pays off both here (heavy drawbridges across the marsh channels) and back at the quarry (clean stroke-controlled tippers and gates).
- **Palette ([Art Style](art-style.md)):** Wet-tinted `earth`, `gravel`, sedge-toned `grass`, damp `quarry_rock`, weathered `oak_beam`/`oak_board`, oxidized `copper_plate` rock accents (new CC0 Poly Haven mud/slime/copper-ore scans may be added later via `art/textures/src/materials.rs`).

### 5.3 Area 3 · Mountain Seam (Tier 3)

- **Role:** High-altitude heavy-industry district where vertical gain and bulk tonnage expose starter timber torque limits and motivate steel, rails, modular processors, and `M6` vehicles.
- **Terrain & Features:**
  - Rises behind the quarry's `+12 m` rim in three broad, stepped natural mining benches at **`Y = +36 m`**, **`+48 m`**, and **`+64 m`**, carved into the flank of the northern Ironback Crags.
  - **Exposed Strata:** Thick horizontal seams of matte-black **coal** (`Y = +44..+50 m`) and pale layered **limestone** (`Y = +34..+42 m` and `+58..+64 m`) run cleanly across the sunlit cliff face, visible from the quarry rim `250 m` away.
  - **The Collapsed Adit (`(-96, +48, -280)`):** An old goblin tunnel mouth choked by a rockslide, with bent iron track spikes and a splintered wooden ore chute spilling grey scree down toward the foothills — hinting at rail haulage and pointing straight into deeper mountain seams.
- **Engineering Challenge:** Getting bulk coal and limestone down `36–52 m` of elevation (or smelting steel on-site and shipping ingots down) pushes players to grade switchback roads with Flatten/Grade, build multi-stage heavy lifts or inclined rail tramways, and experiment with **cam-driven drop hammers** vs. **powered crushing rollers** (`M5.2`). Slag produced by steel smelting doubles as fill stock for embankments and causeways.
- **Palette ([Art Style](art-style.md)):** `quarry_rock`, pale `cut_stone`-toned limestone rock beds, matte dark-charcoal coal bands, `gravel` scree aprons, rusted `iron_bar`/`iron_plate` remnants.

### 5.4 Area 4 · Fungal Cavern (Tier 4)

- **Role:** Subterranean deep-shaft milestone combining vertical heavy-load hoisting with the game's first sustained deep-creature territory (`M5b`).
- **Terrain & Features:**
  - A network of three interconnected natural karst chambers beneath the eastern plateau (`Y = -18 m` down to `-58 m`), supported by massive damp limestone pillars and threaded by the noisy underground river that drains out of the Flooded Marsh.
  - **The Roaring Sink (`(+160, 0, +88)`):** A `32 m`-wide collapsed sinkhole on the eastern scrub plateau. Water tumbles over its mossy western lip into the gloom `38 m` below, sending up cool spray and a steady waterfall roar audible from `120 m` away. Daylight pours down the sinkhole shaft, illuminating the cavern's upper shelf fungi and draped silk curtains.
  - **The Sunken Drain (`(+72, -16, +184)`):** A natural water-carved tunnel linking the eastern edge of the Flooded Marsh to a mid-level cavern balcony (`Y = -22 m`), providing a dry ledge for scouting the main vault.
  - **Silk Groves (`(+184, -42, +48)` and `(+144, -52, +96)`):** Dense curtains of pale dusty **spider silk** (`spider_silk`) stretched between cavern pillars and towering layered shelf fungi. Lower alcoves (`Y = -48` to `-58 m`) hold high-yield iron and copper pockets beside dark rock fissures.
- **Engineering Challenge:** The `40–58 m` drop from the surface plateau exceeds basic hemp rope's rated capacity under heavy ore/silk cages. Players first lower light scouting lifts or descend from the Sunken Drain, harvest silk to spin **Braided Heavy Cable** and build a **Reinforced Drum**, and fortify their shaft head against awakened cavern creatures.
- **Palette ([Art Style](art-style.md)):** Wet dark `quarry_rock`, `gravel` riverbeds, dusty off-white `spider_silk`, muted realistic fungi in bone, ochre, umber, and damp olive (strictly **no bioluminescence** — lit solely by sinkhole daylight shafts and player-placed orange `embers` braziers/lanterns).

### 5.5 Area 5 · Ruined Workshop (Tier 5)

- **Role:** Late-game engineering showcase across a dramatic chasm, rewarding mastery of bridging/cableways/deep tunneling with wireless runic control and inspectable master contraptions.
- **Terrain & Features:**
  - **The Split Gorge (`X ≈ +200` to `+248 m`):** A sheer `48–60 m`-wide, `50 m`-deep canyon slicing north-east between the eastern plateau and the Workshop Crag. The subterranean river emerges from the northern Fungal Cavern wall into the gorge floor (`Y = -32 m`) and rushes east toward the Great Rift.
  - **The Crag & Workshop Hall (`(+312, +24, -152)`):** A weathered medieval stone-and-timber hall crowning a flat-topped rock promontory. On the western rim of the crag sits a broken stone bridge abutment matching an opposite abutment on the plateau (`(+192, +18, -152)`). Inside the roofless hall stand salvageable, partially jammed goblin contraptions (a multi-stage cam crusher, a counterweighted gate, and a rusted relay tower) that players can inspect, repair, or capture as blueprints (`M5.4`).
  - **Carved Rune Archways:** Tall `cut_stone` pillars inlaid with weathered teal `rune_stone` glyphs frame the workshop's west gable and broken abutment—the only teal magic glow on the surface horizon.
  - **The Under-Crag Crystal & Silver Vault (`(+320, -16..-68, -152)`):** Beneath the workshop's timber trapdoor plunges a braced ancient shaft opening into a deep fractured cavern (`Y = -44` to `-68 m`) veined with **silver** and raw **crystal** seams beside deep Abyssal fissures.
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
| **North / North-West (`-Z, -X`)** | `~260 m` | Sunlit terraced cliffs slashed with black coal and pale limestone bands; splintered wooden chute & scree fan | **Mountain Seam** (T3) |
| **East-South-East (`+X, +Z`)** | `~190 m` | Jagged sinkhole lip on the scrub plateau, rising mist wisps, and a steady underground waterfall roar | **Fungal Cavern** (T4) |
| **East-North-East (`+X, -Z`)** | `~340 m` | Tilted timber crane silhouette and faint teal `rune_stone` archways perched beyond the dark Split Gorge | **Ruined Workshop** (T5) |

### 6.2 Discovery Paths & Multi-Route Connectivity

```mermaid
flowchart LR
    Q["1. The Quarry (T1 · Y 0..+12)<br/>Start & M3 Goal"]
    M["2. Flooded Marsh (T2 · Y -14)<br/>Follow stream south"]
    S["3. Mountain Seam (T3 · Y +48)<br/>Climb scree / switchback north"]
    F["4. Fungal Cavern (T4 · Y -38)<br/>Roaring Sink or Sunken Drain"]
    W["5. Ruined Workshop (T5 · Y +24 / -60)<br/>Cross Split Gorge or tunnel deep"]

    Q -->|"Stream gully (240 m, gentle -14 m)"| M
    Q -->|"Scree slope / graded road (260 m, +36 m)"| S
    Q -->|"East plateau trail (190 m) + 38 m shaft"| F
    M -->|"Sunken Drain karst tunnel (dry scout ledge)"| F
    S -->|"High ridge road to Gorge Abutment"| W
    Q -->|"East plateau road to Gorge Abutment"| W
    F -.->|"Deep under-gorge tunnel (Zone 2/3 danger)"| W
```

1. **Quarry → Flooded Marsh (T1 → T2):**
   - *Primary route:* Follow the quarry's waterwheel stream south through a gentle rocky creek gully (`Z = +40` to `+140`, dropping `14 m` at `<= 10°` grade). No gear is required to walk there; timber beams and decks quickly turn muddy crossings into reliable cart/belt paths.
   - *Sightline cue:* Green oxidized copper streaks on the eastern marsh cliffs draw players straight to the Flooded Gallery arches.
2. **Quarry → Mountain Seam (T1/T2 → T3):**
   - *Primary route:* Leave the north-west corner of the quarry rim (`(-32, +12, -48)`) and follow the pale scree trail curving up the western foothills to the `+36 m` and `+48 m` benches. A natural `15°–18°` shoulder can be shaved with Flatten/Grade into a smooth `10°–12°` road for `M6` haulers or steel rail tracks.
   - *Alternative route:* Build a heavy vertical or inclined cliff lift straight up the face behind the quarry once T2 hydraulics or T3 steel torque are available.
3. **Marsh & Quarry → Fungal Cavern (T2/T3 → T4):**
   - *Scout route (safe peek):* Follow the marsh's eastern outflow stream into the **Sunken Drain** (`(+72, -16, +184)`), emerging on a dry cavern balcony overlooking the giant shelf fungi and silk curtains.
   - *Direct surface route:* Walk east across the scrub plateau from the Quarry Rim (`Y = +8 m`) toward the sound of rushing water at **The Roaring Sink** (`(+160, 0, +88)`). Players can build a cantilevered winch crane over the sinkhole lip or sink a vertical mine shaft anywhere across the eastern plateau directly into the cavern ceiling.
4. **Valley → Ruined Workshop (T3/T4 → T5):**
   - Players have **three distinct engineering routes** across the `50 m`-wide Split Gorge:
     - *Bridge Route:* Construct a heavy steel-truss or hydraulic drawbridge between the matching ruined stone abutments at `(+192, +18, -152)` and `(+244, +20, -152)`.
     - *Cableway Route:* Anchor a T4 braided spider-silk cable hoist from the high eastern shoulder of the Mountain Seam (`(+128, +42, -216)`) spanning down to the workshop's crane terrace.
     - *Under-Gorge Tunnel Route:* Dig north-east from the deep Fungal Cavern (`Y = -52 m`) beneath the gorge river floor and bore upward into the Under-Crag Crystal Vault—avoiding the surface span entirely at the cost of navigating Depth Zone 2/3 creature territory.
5. **Co-op & `M6` Vehicle Logistics Loop:**
   - A continuous low-grade valley floor corridor (`<= 14°` natural slopes before grading) links the **Foreman's Apron**, **Quarry Rim**, **Flooded Marsh West Bank**, **Mountain Seam Foothill Depot**, and **West Gorge Abutment**, giving player-built `M6` wheeled haulers and outpost docking stations clean overland circuits between streamed chunks.

---

## 7. Deep Digging and Creature Wake Zones

*"Shallow digging is safe. Digging deep wakes creatures. ... Depth is the greed in the title: better ore, more danger."* — [Game Outline](game-outline.md), [M5b](roadmap/m5b-something-lurks-below.md).

### 7.1 Hard Safety Guarantees

- **M3 Quarry Safe Envelope:** Inside `X ∈ [-64, +64]`, `Z ∈ [-64, +64]`, `Y >= -18 m`, creature waking is **permanently disabled**. Players can carve ramps, shafts, smelter pads, and basements anywhere in the quarry without ever facing an attack during `M3` or normal surface play.
- **No Surface Raids:** Shallow crust (`0` to `16 m` below local natural surface) and all sunlit surface areas are safe. Creatures belong strictly to the deep; they halt at daylight thresholds and surface shaft collars rather than raiding surface factories ([Game Outline](game-outline.md)).
- **Repairable Damage & Conserved Cargo:** Awakened creatures jam gears, loosen beams, and block lifts (using the standard `Stalled` / `Blocked` cues in [Decision 002](decisions/002-building-and-parts.md)), but never permanently erase parts or destroy cargo (`WorldLedger` totals stay conserved across combat, save, and reload). Downed goblins wake at the nearest surface camp (starting with the Foreman's Apron) with all carried items intact, or can be revived immediately by a teammate.

### 7.2 Depth Strata and Wake Rules

Wake sensitivity is determined by **vertical depth** (both world `Y` and depth below local untouched surface) combined with **local excavation/machinery noise**:

| Zone | Depth Envelope | Where It Appears on the Map | Wake Behavior & Warning | Resources Tempting Players Down |
| --- | --- | --- | --- | --- |
| **Zone 0 · Safe Crust** | `0` to `16 m` below local surface; plus all of Quarry down to `Y = -18 m` | Entire surface valley, Quarry pit & rim, upper Marsh banks, upper Mountain Seam benches, Workshop surface hall | **Never wakes creatures.** Safe for grading roads, foundations, shallow basements, and M3 tests. | Surface iron, oak, stone, marsh slime/oil, upper coal & limestone benches |
| **Zone 1 · Tremor Band** | `16` to `26 m` below local surface (approx. `Y = -16` to `-26 m` under central valley; deep interior of Mountain Seam) | Under-quarry below `Y = -18 m`, upper Flooded Gallery back tunnels, Roaring Sink upper rim, deep coal drifts | **Warning buffer.** Digging or loud machines trigger tells (ceiling dust trickle, pebble drops, low scrapes, shaking lamps). Only sustained heavy vibration or breaching a marked fissure wakes a lone scout. | Extended iron veins, deeper copper shoots, thicker coal beds |
| **Zone 2 · Active Deep Strata** | `Y = -26 m` to `-56 m` (and `> 26 m` deep inside the Mountain Seam core) | **Fungal Cavern** vaults (`-22..-58 m`), **Flooded Under-Galleries** (`-24..-44 m`), **Deep Mountain Roots** (`-24..-52 m`), **Upper Workshop Vault** (`-26..-52 m`), and deep shafts dug beneath the Quarry | **Active creature territory.** Digging, powered miners, and loud processors (especially cam-driven drop hammers) build wake pressure. A `10–15 s` warning window (falling dust, resonant growls, rattling gauges) precedes emergence so players can drop hinged gates, trigger traps, or ready hand weapons. | Spider silk nests, high-density copper/iron roots, dense coal, upper silver seams |
| **Zone 3 · The Greed Floor** | `Y = -56 m` to Bedrock at `Y = -88 m` | Continuous deep seam above the Black Ironstone Slab — richest directly under **The Quarry Deep Shaft**, the **Abyssal Cavern Floor**, and the **Crystal-Silver Rift** under the Ruined Workshop (`-52..-82 m`) | **High wake sensitivity.** Both carving and running noisy automated haulage quickly alert tougher deep creatures. Demands deliberate engineered choke points (winch-dropped iron gates, hydraulic ram barriers, guarded hoist shafts) and co-op defense. | Richest iron motherlodes, pure crystal clusters, high-yield silver veins |

### 7.3 How Danger Zones Relate to the Five Areas

1. **The Quarry's Hidden Temptation ("Greed Below"):** The quarry floor itself is completely safe down to `Y = -18 m`. Later in the game, players who realize they can sink a shaft straight beneath their established starter factory hit Zone 1 tremors around `Y = -22 m`, Zone 2 iron roots at `Y = -30 m`, and a rich Zone 3 iron motherlode at `Y = -68 m`—turning their own starting pit into a vertical engineering-and-defense challenge whenever *they* choose to dig deeper.
2. **Flooded Marsh Under-Galleries:** Surface marsh gathering and water-level copper arches stay in Zone 0/1. Pushing deeper below the drowned galleries (`Y < -26 m`) for richer copper and dry under-cavern shortcuts enters Zone 2.
3. **Mountain Seam Deep Core:** Surface benches (`Y = +36..+64 m`) are Zone 0 safe for open-pit coal/limestone mining. Tunneling more than `26 m` horizontally/vertically straight into the dark mountain heart hits Zone 1 tremors and Zone 2 deep seams.
4. **Fungal Cavern (Natural Zone 2 Hub):** Because the cavern floor sits at `Y = -38` to `-58 m`, players naturally meet active creatures here first while harvesting spider silk—encouraging them to build fortified hoist cages and defensive gates using normal parts before pushing into Zone 3.
5. **Ruined Workshop Vault (Zone 2 → Zone 3 Climax):** The surface ruin (`Y = +24 m`) is safe to explore and salvage once bridged, letting players inspect contraptions in peace. Descending the cracked shaft beneath the workshop floor drops straight into Zone 2/3 crystal and silver seams just above the `Y = -88 m` bedrock.

### 7.4 Authored Fissure Pockets (Supporting Both `M5b` Pathfinding and Fallback)

Every Zone 2 and Zone 3 pocket includes authored dark crack/fissure recesses along natural cavern walls and deep rock strata. Under the primary `M5b.1` (`GW-006`) design, creatures emerge from nearby fissures and navigate player-carved tunnels toward noise sources. If the [`M5b` fallback](roadmap/m5b-something-lurks-below.md) is needed (*"let creatures come out of the rock at set spots near the players instead of walking long distances"*), these same pre-placed fissure pockets serve as deterministic emergence points without redesigning the map.

---

## 8. Implementation Alignment and Phased Rollout

To stay consistent with [`AGENTS.md`](../AGENTS.md), [`ROADMAP.md`](../ROADMAP.md), and the existing Rust/GDScript split (`factory/land` + `game/geo.gd`), the map rolls out in stages without building any ground twice:

1. **Authoring format (`M3` → `M4`):**
   - Untouched terrain continues to be defined deterministically from overlapping solid blocks (plus negative carve volumes for the Fungal Cavern chambers, Flooded Gallery arches, and Split Gorge) evaluated in plain arithmetic in `factory/land` so Windows and Linux peers generate identical SDF chunks.
   - Only modified chunks are stored in saves and replicated over `ENetMultiplayerPeer` ([Decision 004](decisions/004-dig-anywhere.md)).
2. **Material reuse and CC0 sourcing (`docs/art-style.md`):**
   - Start with the existing CC0 Poly Haven photo-scanned materials already listed in [`game/art/textures/SOURCES.txt`](../game/art/textures/SOURCES.txt) (`grass`, `earth`, `gravel`, `quarry_rock`, `ore_ground`, `cut_stone`, `oak_beam`, `oak_planks`, `iron_plate`, `furnace_brick`, `leather`, `canvas`) plus our painted materials (`copper_plate`, `brass`, `spider_silk`, `rune_stone`, `embers`, `charcoal`, `iron_ore`, `iron_ingot`).
   - Any new regional surface scans needed later (for example, wet marsh mud, pale limestone, coal strata, or shelf-fungus bark) must use CC0 sources (such as Poly Haven), be logged in `game/art/textures/SOURCES.txt`, and be generated via `art/textures/src/materials.rs`.
3. **Milestone rollout order:**
   - **`M3` (Quarry with a Friend):** Author the Quarry core `(0, 0, 0)` on the canonical world coordinates with `12 m` cliff, `60` ore fixture, and locked boundary test; keep outer regions as distant landmark silhouettes.
   - **`M4` (Dig Anywhere, Together):** Turn on `8 m` chunk streaming across the full `896 × 896 m` playable basin, coarse distant LOD, locked world edges, and `Y = -88 m` bedrock slab.
   - **`M5` (Expansion & Blueprints):** Populate Regions 2–5 one bottleneck at a time (Flooded Marsh → Mountain Seam → Fungal Cavern → Ruined Workshop) along with their regional resources and ruined contraptions.
   - **`M5b` (Something Lurks Below):** Enable Zone 1 tremor warnings and Zone 2/3 creature waking and fissure emergence, keeping Zone 0 and the M3 Quarry envelope strictly safe.
   - **`M6` (Factory on Wheels):** Verify low-grade valley haulage corridors and outpost docking pads between Quarry, Marsh, Mountain Seam, and West Gorge Abutment.
