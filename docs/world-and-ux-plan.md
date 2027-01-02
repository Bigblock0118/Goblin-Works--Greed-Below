# Goblinworks · Story, Workforce, Traversal, Audio & UX Plan

**Status:** Locked design plan
**Related:** [Game Outline](game-outline.md) · [Map Plan](map-plan.md) · [Materials Plan](materials-plan.md) · [Crafting System](crafting-system.md) · [Open Areas Plan](open-areas-plan.md) · [ROADMAP](../ROADMAP.md)

---

## 1. Storyline & Act 1–5 Campaign Arc ("Crew #4 & The Nailed Sinkhole")

- **Premise:** **Goblinworks Crew #4** (Foreman Grizzle, Scout Splinter, Tinker Clank, and the players) bought a suspiciously cheap valley charter abandoned overnight by **Crew #3**, who left soup in the toolbox and *nailed the Roaring Sinkhole shut from the outside*.
- **Act Progression:** Driven by **Foreman Grizzle's Quota Board** (starting with the `20 Iron Ingot` Quarry Rim Quota -> `qm_complete` celebration, **Charter Rank 1**, Camp Bell recruits, and Act 2 Marsh contract) plus **Found Crew #3 Mishap Logs** across all 5 regions, culminating in **Act 5: Bridging the Split Gorge and powering the Great Under-Crag Motherlode Hoist**.

---

## 2. Inventory, Carry Limits & `30 m` Stockpile Auto-Pull

- **`30 m` Stockpile Auto-Pull:** Placed `Chest`s, `Bin`s, and Camp Stockpiles within `30 m` automatically supply Build Mode (`B`), the Workbench, and the Anvil, with 100% refund on removal.
- **Over-Stuffed Goblin Waddle:** Carrying light loads (`<= 24` ore-equivalents) runs at full speed; carrying `25+` heavy ore/coal/stone triggers **Over-Stuffed Waddle** (creaking leather, comical wide-legged waddle, slower walk, no sprint/jump) so bulk valley haulage rewards lifts, chutes, goblin porters, minecarts, and haulers.

---

## 3. Vertical Traversal & Forgiving Slapstick Safety

- **Structural Access Kit:** Buildable **Wooden Ladders**, **Catwalk Stairs**, and **Guardrails**.
- **Wrench-Hook Ziplining:** Press `E` with the Builder's Wrench on any sloped taut rope or braided-silk line to ride downhill across cliffs and gorges.
- **Slapstick Fall Gear:** Forgiving knockdown wheeze instead of cheap instant-death resets, **Marsh-Slime Cushion Pads** at shaft bottoms, and a craftable **Patched Canvas Rag-Chute** (`2 Canvas + 2 Rope`).

---

## 4. Functional Goblin Workwear & Earned Trophy Hats

Body/face/beard sliders stay free in `F7` ([`game/art/goblin_look.gd`](../game/art/goblin_look.gd)), while headgear in [`game/art/goblin_gear.gd`](../game/art/goblin_gear.gd) provides light craftable/earned perks:
- **Miner's Candle-Cap (`miner_cap`):** Hands-free flickering underground headlamp.
- **Brass Tinker's Goggles (`goggles`):** Keeps `[◯]/[▶]/[⚡]/[✖]` machine state badges & RPM visible while holding hand tools or weapons.
- **Cooking-Pot (`pot`) & Riveted Horned Helmet (`helmet`):** Deflects falling cave rubble & cuts creature stagger with a metallic *CLANG!*.
- **Foreman's Top Hat (`top_hat`) & Pointy Hat (`pointy`):** Earned Quota Rank trophy hats.

---

## 5. Recruitable Goblin Workforce (`~10–12` Workers, 3D Point-and-Assign)

- **Recruitment:** Rescue named Crew #3 survivors stuck in slapstick predicaments in outer regions **and** summon randomized `GoblinLook` recruits at the **Camp Bell** as Quota Rank rises (scaling up to `~10–12` workers).
- **3D Point-and-Assign (`L`-style, Zero Spreadsheets):**
  - **Cranker:** Turns an unpowered `Winch`, `Crusher`, or `Bellows` (`0.6x` waterwheel speed).
  - **Basket Porter:** Hauls cargo between a `Source Bin/Chest` and `Target Hopper/Smelter/Chest` along built decks, stairs, ladders, and bridges (tracked on `WorldLedger` for exact conservation).
  - **Stoker / Fixer:** Feeds nearby `Kiln`/`Smelter`/`Boiler` fireboxes from a fuel chest and whacks leaky pipes or loosened posts.
  - **Gate Watchman:** Rings an alarm bell and pulls a drop-gate `Lever` on `M5b` deep tremors.
- **Camp Soup Cauldron Buff:** Workers never starve or desert; hot soup grants `125%` hustle pace, while an empty pot drops them to `75%` pace with union grumbles, shovel-leaning, comic naps (woken by the Camp Bell), and two-handed dangling if a crane boom lifts under them.

---

## 6. Music, Cave Acoustics & 5-Channel Soundscape

- **Sparse Event-Driven Acoustic Score:** Short lute, hurdy-gurdy, concertina, jaw-harp, and soft anvil cues at dawn, dusk, machine milestones, new vistas, and deep tremors—leaving `~70%` of build time open for mechanical audio diagnostics.
- **5 Audio Sliders & Cave Reverb:** `Master`, `Effects`, `Machines`, `Voices`, and `Music` sliders + automatic `CaveReverb` underground (`D >= 8 m`) + expanded `kokoro-onnx` voice barks.

---

## 7. Streamlined Controls & Goblin Tinker's Sketchbook

- **Clean Core Keys + Hold-`Q` Builder's Radial Wheel:** Everyday tactile keys (`B, E, T, L / Shift+L, R, V, G, H, C, Tab, MMB`) plus a **Hold-`Q` Radial Wheel** (*Select/Group · Save Blueprint · Stamp Blueprint · Upgrade/Silk · Safe Reset · Toggle Water Power*), full keybind remapping, and a Settings toggle for `F1–F4` Dev Shortcuts.
- **`Tab` Sketchbook & Quota Tabs:** *Parts & Bag*, *Pocket Craft*, *Sketchbook & Quotas* (Quota tracker, charcoal mechanical diagrams, and Crew #3 Mishap Logs), and *Controls*.
