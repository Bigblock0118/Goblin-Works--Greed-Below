# Decision 002 — Building Controls, Part Taxonomy & Legible Machine States

**Decision date:** 2026-12-31
**Status:** Locked for `M1`–`M3` (re-refined during `M1` playtest)
**Related:** [ROADMAP](../../ROADMAP.md) · [M1 Build by Hand](../roadmap/m1-build-by-hand.md) · [M2 Make It Move](../roadmap/m2-make-it-move.md) · [Game Outline](../game-outline.md)

---

## 1. Answer to PR #1 Question 1

> *Can a player make both a drawbridge and a freight lift with the proposed parts?*

**Yes.** Under the Compound `Assembly` + Controlled `Actuator` model ([Decision 001](001-engine-and-physics.md)), both contraptions share identical structural decks, beams, and brackets:

- **Drawbridge:** `Static Frame + Hinge Actuator (axis, 0°..90° stops) + Deck Assembly + Winch/Ram Drive + Limit Stops`.
- **Freight Lift:** `Anchored Shaft Frame + Guide Rails + Deck Assembly (with side lips) + Winch Actuator (0..12 m stops) + Limit Stops`.

No special-case "Drawbridge Block" or "Elevator Prefab" is permitted; starter examples are composed strictly from reusable atomic parts and remain editable down to the individual beam.

## 2. Unified Part Taxonomy

| Category | Role | Initial Milestone |
| --- | --- | --- |
| **Structural** | Beams, decks/platforms, guard lips, supports, brackets, auto-embedding ground anchors, mounting frames | `M1` |
| **Actuator** | Hinge/pivot, winch drum + taut cable path, guide rails, adjustable ram/screw drive | `M2` *(hydraulic ram tier in `M5`)* |
| **Power** | Waterwheel/stream PTO, shafts, bearings, bevel gears, rope belts | `M2` *(onboard engine/flywheel in `M6`)* |
| **Control** | Hand lever, clutch/reverser, contact limit stop, mechanical trip linkage | `M2` *(runic relay in `M5`)* |
| **Logistics** | Hopper, gravity chute, powered slat belt, tipper/cage coupler, storage bin, receiving chest | `M3` |
| **Processor** | Powered miner, starter crusher, charcoal smelter; later modular feed, cam-hammer, crushing rollers | `M3` *(modular in `M5`)* |
| **Vehicle** | Wheel hubs, suspension mounts, steering hinges, operator seat, cargo lock, docking clamp | `M6` |

## 3. Precision Construction & Pre-Commit Feedback

- **Placement modes:** Free placement + toggleable grid/surface/angle snapping (`15°` / `45°` / `90°`), local-axis offset nudge, and rotation gizmos.
- **Pre-commit validation:** Every pending place, resize, material swap, move, or delete evaluates **before** mutating the world, displaying:
  - valid vs. invalid attachment sockets;
  - unacceptable part/terrain intersections (accounting for rail/belt rock-overlap tolerance);
  - structural support loss warnings (*"removing this support leaves N parts unanchored"*).
- **Pre-commit motion sweep:** Selecting or hovering a connected actuator plays a translucent ghost sweep across its stop-to-stop range (`min..max`) and flags world-space obstruction contacts before power is turned on.
- **Multi-part grouping & Undo:** Box/subtree grouping supports move, rotate, duplicate, delete, and atomic multi-step Undo/Redo via `WorldAuthority`.

## 4. Four Legible Machine States (Accessibility-Safe)

Every actuator, shaft, and machine broadcasts exactly one canonical state using **motion, silhouette/gauge, audio, and shape/icon markers** (never color alone):

| State | Meaning | Visual / Gauge Cue | Audio Cue |
| --- | --- | --- | --- |
| **`Idle`** | No active power or commanded to hold | Stationary, neutral gauge needle, hollow-ring badge | Silence or gentle ambient click |
| **`Powered`** | Operating normally within rated load | Steady motion/rotation, gauge in green band, triangle badge | Rhythmic wooden/copper hum & gear tick |
| **`Stalled`** | Connected load exceeds torque/rated capacity | Shaking/strain sway, jittering red-band needle, lightning/bar icon | Heavy timber creak, grinding slip, low thud |
| **`Blocked`** | Swept obstruction or full output buffer | Paused flush against stop/item, pulsing X/stop-gate icon | Sharp clunk/bump + hiss or latch rattle |

Every `Stalled` or `Blocked` assembly exposes a **Safe Reset** action that clears the latch and returns safely without deleting any inventory.

## 5. How Parts Connect (added 2027-01-01, after the first playtest)

In the first playtest, Block could place parts but couldn't work out how to connect them, and asked that parts combine freely enough for unpredictable designs. So:

- **Placing connects.** A part placed against an empty hinge or ram is moved by it. A winch or rope pulley takes the deck or bin right below it. Machines pass material to the nearest one that accepts it. One undo takes back the part and its connections. `L` connects by hand, and either part can be picked first.
- **Moving parts carry moving parts.** A hinge can stand on a lift, and an arm can have several joints. Each part is held by its nearest hinge, winch or ram, and everything further up moves it too. A part can't move itself, and two that don't ride on each other can't move the same part.
- **A ram pushes** whatever is against its end, in a straight line, or swings a hinge.
- **The screen says what to do next** for the part under the crosshair, and marks everything it could connect to.

Bins carry only raw ore for now, so a lift can't yet carry crushed ore or ingots.

## 6. Power, Ropes and Hinges (added 2027-01-01, after the second playtest)

Block found that a winch's connections didn't make visual sense, and asked for hinges that are only pivots, a lock on them that even machinery can't overcome, and winches that are cranked by hand or driven through clutches and pulleys. So:

- **Power runs through belts you can see.** Every powered machine needs a belt from a waterwheel (Block's choice). A belt reaches 15 m in a straight line and can't pass through the ground. A **pulley** takes it further or around a corner, and a **clutch** stops or starts everything after it. Belts attach by themselves when they can reach. There is no power at a distance any more.
- **A winch is turned by a belt, or cranked** by holding `T`. It stays where you stop.
- **Ropes lift straight up.** What a winch lifts hangs right below it, or below a **rope pulley** that its rope goes over. A rope to a hinge takes hold of the far edge of what swings, and is refused from where it could not pull.
- **A hinge is a pivot.** It starts locked, so nothing falls while you build. `E` unlocks it: its load then falls, swings and comes to rest on whatever is in the way, unless a winch, ram or belt holds it. Hold `T` to push it by hand. Locked, nothing moves it.
- **Only what would jump back is refused.** Belts, ropes and hanging parts can be changed while something is away from where it was built. Building on it waits until it is back.

## 7. Gears and Mechanical Logic (added 2027-01-01)

Block asked for gears that carry power and change its direction, driveshafts, simple universal joints, and parts for building transmissions and mechanical logic. There is no ready-made gearbox or logic block: players build them from these.

**Turning**

- Every turning part has a speed in turns a minute (rpm) and a direction. Half the speed gives a winch twice the strength. Backwards, a winch, ram or powered hinge moves the other way. Miners and crushers work either way, faster or slower.
- **Gears** are 0.5 to 2 m wide and mesh when pointed at each other's rims. **Bevel gears** turn a corner. **Driveshafts** carry turning in a straight line, through gears and into waterwheels, clutches, pulleys, winches, hinges and machines. Two **universal joints** run a driveshaft at up to 45 degrees, and to things that move.
- A belt runs across a driveshaft, never along it.
- Two paths that would turn a part at different speeds stop everything they join. The screen says so. That is why a gearbox needs clutches.
- **One waterwheel turns at 20 rpm and gives 100 power.** Speed costs power (Block's choice): what a machine takes is its rpm times the number below, whether busy or not. Gears, belts and shafts take none. If the machines need more than their waterwheels give, everything slows by the same share: 200 needed of 100 given runs at half speed.
- **Every machine has a least and a most speed**, and so a least and a most power (Block asked for both, and for sums that are easy to do). Outside them it stops and says "too slow" or "too fast". It still takes power, because it still turns. Aiming at a part shows its range, its rpm, what it takes, and how much of its waterwheels' power is used.

| Machine | Runs at | Power per rpm | Power |
| :--- | :--- | :--- | :--- |
| Miner, crusher | 10 to 40 rpm | 1 | 10 to 40 |
| Winch | 5 to 60 rpm | 1 | 5 to 60 |
| Ram, powered hinge, smelter's conveyor | 10 to 40 rpm | 0.5 | 5 to 20 |

These numbers are in `parts.rs` and will be tuned by playtesting.

- **Waterwheels chain together** and add up their power: side by side on one axle, by a belt, or through shafts and gears. They must all turn the same way at the same speed.

**Logic**

- A rod is pulled or not. **Levers**, **trip plates** (something moving touches them), **governors** (a shaft turns fast enough) and full bins and chests pull rods.
- A **linkage** pulls when any, all or none of its rods are pulled, or changes each time. A **timer** passes a pull on later. Each takes one step, so linkages can run in a circle to remember or tick.
- A pulled rod lets a clutch out, unlocks a hinge, and sends a winch or ram to its far end. Released, each goes back.
- Trip plates give way, so they never stop what touches them. They don't feel players.
