# Goblinworks · Open Areas Design Plan (`M4`–`M6`)

**Status:** Locked design plan
**Related:** [Game Outline](game-outline.md) · [Map Plan](map-plan.md) · [Materials Plan](materials-plan.md) · [Crafting System](crafting-system.md) · [World & UX Plan](world-and-ux-plan.md) · [ROADMAP](../ROADMAP.md)

## Locked Core Decisions

1. **Creature Wake Trigger (`M5b`):** **Cover Depth + Machine/Digging Noise together** — quiet Crushing Rollers & Silk Cables allow stealthier deep mining than loud Cam-Driven Drop Hammers and blasting kegs.
2. **Deep Defense & Slapstick Combat (`M5b`):** **Normal-kit mechanical traps** (trip-plate drop-gates, hammer smashers, thumper decoys, floodlamps) **paired with craftable goblin hand weapons, including comedic contraption weapons** that fit *"serious world, hilarious goblins"*.
3. **Transport Rollout (`T3` -> `M6`):** **Snap Rail Tracks & Winch-Hauled Minecarts first (`T3`)**, followed by **Freeform Wheeled Haulers & Outpost Docking Clamps (`M6`)**.
4. **Steam & Water Piping (`M5.2`):** **Discrete placeable pipe segments** that visibly spray joint leaks and lose pressure over distance until caulked with **Marsh Slime** or upgraded in-place to **Forged Steel & Brass Pipes**.

---

## 1. Modular Custom Processors & Power Ladder (`M5.2`)

- **Modular Processors (conserving exact `WorldLedger` ratios alongside the compact Act 1 baseline machines):**
  - **Cam-Driven Drop Hammer** (`Anvil Bed + Cam Shaft Hammer + Hopper`, `5–25 rpm`): High-torque 2-ore burst crushing; never stalls at low RPM, but generates heavy underground tremor noise (and doubles as a hallway trap).
  - **Twin Crushing Rollers** (`Roller Pair + Hopper + Chute`, `20–60 rpm`): Smooth, continuous, low-vibration crushing ideal for deep Zone 2/3 shafts.
  - **Bellows-Fed Blast Furnace** (`Brick Blast Chamber + Mechanical Bellows`): Doubles iron smelt rate and unlocks Act 3 **Steel** (`2 Iron + 1 Coal + 1 Limestone -> 2 Steel + 1 Slag`).
  - **Workshop Sawmill & Trip-Hammer:** Automates crafting of dressed planks, **Iron Fittings**, and **Iron Mechanisms**.
- **Power Ladder:**
  - **Waterwheel (`100 power @ 20 rpm`):** Requires placement in authored flowing stream/waterfall channels.
  - **Canvas Windmill (`60–130 power`):** Outdoor surface ridges only (`+Y` elevation bonus on Mountain Seam benches; `0` underground).
  - **Copper Steam Boiler & Leaky Water Pipes (`300 power @ 30 rpm`):** Runs anywhere (including deep underground) when fed Charcoal/Coal and piped water; leaky early joints spray water until sealed with Marsh Slime or retrofitted to Steel/Brass.

---

## 2. What Lurks Below — Creatures, Defenses & Slapstick Weapons (`M5b`)

- **Safety Invariants:** Zone 0 (`D < 16 m`) and the `M3` Quarry (`Y >= -18 m`) are permanently creature-free. No surface raids, no deleted parts, and zero lost cargo (`Loosened` / `Blocked` parts repair in place with the Wrench).
- **Grounded Bestiary (1st proven in `GW-006` before expanding):**
  1. **Rock-Borer Grub** (Zone 1–2): Blind segmented burrower that wedges into gears/belts or gnaws hemp ropes.
  2. **Cave Silk-Stalker** (Zone 2 Fungal Cavern): Blind ceiling-ambush arachnid that webs over hoppers/winches and recoils from bright floodlamps/steam.
  3. **Ironback Delver** (Zone 3 Greed Floor): Heavy armored mole-brute that batters unreinforced oak posts until stopped by iron/steel drop-gates or hydraulic rams.
- **Craftable Goblin Weapons (Grounded Metal + Goblin Slapstick):**
  - **Heavy Monkey-Wrench / Pickaxe** — Repairs `Loosened` machines on friendly swing, whacks critters on enemy swing.
  - **Cast-Iron Skillet & Pot-Lid Buckler** — Off-hand block + *CAST-IRON GONG!* stagger bash onto Trip Plates.
  - **Over-Wound Spring-Boot Launcher (Punt Gun)** — Fires a rope-tethered iron-toed workboot with massive knockback (and slides the firing goblin backward on wet slime).
  - **Screaming Kettle Steam-Lance** — Pressurized copper backpack kettle with a shrieking brass tea-kettle whistle that blasts webs and panics Silk-Stalkers.
  - **Fermented Marsh-Slime Jar ("Glue-Bomb")** — Coats tunnel floors to pin critters under Drop-Hammers or skid charging Delvers past turns.
  - **"Do Not Light Indoors" Blasting Keg** — Sputtering mining charge that carves a `2.5 m` rock pocket, launches brutes, and leaves nearby goblins soot-faced and coughing.

---

## 3. Vehicles, Minecarts & Outpost Docking (`T3` -> `M6`)

1. **Step 1 · Rails & Winch-Hauled Minecarts (`T3`):** Wooden & steel rail tracks snap along graded ramps (`<= 25°` incline haul, `<= 12°` rolling); Minecart Bogies carry Bins/Chests/Tippers/Seats and hook directly to Winches/Braided Silk Cables for steep mountain funiculars.
2. **Step 2 · Freeform Wheeled Haulers & Docking (`M6.1`–`M6.3`):** 6 atomic parts (**Wheel Hub & Leaf Spring**, **Steering Hinge**, **Driver Seat**, **Wound Flywheel / Compact Steam Boiler**, **Cargo Lock Frame**, and **Outpost Docking Funnel & Clamp**) snapping onto standard `Beam` and `Deck` chassis, gaining `+25%` grip on packed **Slag Roadbeds**.
3. **Step 3 · `M6.4` Go/No-Go Gate:** Short gallery borer, local stream sluice diversion, and self-powered rail locomotive remain gated behind `16.6 ms` reference-PC headroom and `WorldLedger` conservation checks.
