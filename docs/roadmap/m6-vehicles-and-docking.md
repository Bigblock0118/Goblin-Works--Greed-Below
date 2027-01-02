# M6 · Put the Factory on Wheels (Player-Built Vehicles & Docking)

**Status:** Started. Rails, mine carts hauled by hand or winch, docking clamps, and haulers that players drive are built ([rails](../../factory/rules/src/rails.rs), [clamps](../../factory/rules/src/docks.rs), [haulers](../../factory/rules/src/haul.rs), checks for [rails](../../game/tests/rails.gd) and [haulers](../../game/tests/haulers.gd)). The M6.4 gate is not.
**How haulers move:** The factory rules move a hauler and its load as one piece over the ground, instead of Jolt ([decision 001](../decisions/001-engine-and-physics.md), section 2). Cargo cannot fall off, and every player and every save agrees on where it is. It is one part with its wheels, seat and pedals built in; separate hubs and engines can come later.
**Goal:** Prove that the exact same construction kit builds working wheeled vehicles and outpost logistics — and run the Go/No-Go headroom gate before committing to giant late-game engineering experiments.
**Dependencies:** [M4 exit gate](m4-shared-world-and-coop.md) passed *([M5](m5-progression-and-blueprints.md) blueprints and steel/hydraulics recommended first)*
**Decisions:** [001 Engine & Physics](../decisions/001-engine-and-physics.md) · [002 Building & Parts](../decisions/002-building-and-parts.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages

- **`M6.1` Vehicle Parts (Unified Assembly System):** Wheel hubs, suspension mounts, steering hinges, onboard power unit (charcoal/coal engine or wound flywheel), operator seat/controls, and lockable cargo racks/hoppers — snapping onto standard `M1` beams and decks.
- **`M6.2` Driving Over Edited Terrain & Streamed Borders:** Tune wheel suspension/traction over player-carved smooth SDF ramps; guarantee zero cargo ejection, tunneling, or Jolt spikes when crossing streamed chunk borders under full load.
- **`M6.3` Automated Docking & Outpost Transfer:** Mechanical docking clamps, guide funnels, and loader/unloader hoppers so a hauler delivers ore between two outposts, unloads into a smelter line, and survives save/reload + mid-trip co-op reconnect.
- **`M6.4` Long-Term Engineering Experiments Gate (Go / No-Go):** Run bounded `GW-xxx` spikes only after haulers show measured headroom against the `16.6 ms` frame budget:
  1. **Automated Excavation:** Short gallery borer + spoil sorting + strict item conservation (prerequisite for a mountain borer).
  2. **Water Engineering:** Local stream diversion through sluice + waterwheel in a bounded basin (prerequisite for connected watersheds).
  3. **Heavy Vehicles / Mobile Factories:** Rail locomotive first (lowest physics risk), then walking rig or lifting envelope only if CPU/physics headroom clears budget.

## Exit Gate

A player-built hauler carries iron between two streamed outposts, docks, unloads with zero mass loss, and survives both save/reload and mid-trip co-op reconnect. Team records an explicit **Go / Defer / Cut** verdict for each `M6.4` experiment.

## Fallback Trigger

If dynamic vehicle physics struggle over rough SDF terrain, introduce firmer traction/wheel-collider smoothing and guide rails/tracks (rail hauler first) before attempting off-road heavy rigs.

## Regression Test Added

`test_hauler_docking.gd` — loaded hauler crosses streamed border, docks, unloads, reloads → conserved cargo & intact chassis.
