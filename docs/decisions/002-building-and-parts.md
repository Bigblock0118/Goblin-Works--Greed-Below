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
