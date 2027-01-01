# M2 · Make It Move (Actuators, Power, Controls & Feedback)

**Status:** Planned
**Goal:** Bring the exact same `M1` structural kit to life with pivots, linear/cable drives, mechanical power transmission, automated cycles, and unmistakable failure states.
**Dependencies:** [M1 exit gate](m1-build-by-hand.md) passed
**Decisions:** [001 Engine & Physics](../decisions/001-engine-and-physics.md) · [002 Building & Parts](../decisions/002-building-and-parts.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

## Work Packages

- **`M2.1` Actuator & Transmission Parts:**
  - **Hinge / Pivot** (configurable axis and min/max angle stops)
  - **Winch Drum + Cable Path + Guide Rails** (vertical or sloped guided travel, rated tension/load limit)
  - **Adjustable Ram / Screw Drive** (configurable stroke length and speed)
  - **Rotary Shaft, Bearing, Bevel Gear & Rope Belt** (mechanical power routing).
- **`M2.2` Pre-Commit Motion Preview:** Ghost sweep animates every part attached to a hinge, winch, or ram across its full stop-to-stop range before power is engaged, highlighting obstruction points in world space.
- **`M2.3` Mechanical Power Network:** Fixed stream/waterwheel power takeoff in the yard. Evaluates network RPM, available torque, connected load, gear ratios, and overload stall (`Stalled` state) deterministically.
- **`M2.4` Controls & Cycle Automation:** Hand lever, clutch/reverser, physical **limit stops** (contact trips that pause, reverse, or trigger a linked actuator), simple mechanical trip linkage, and a **Safe Reset** command that clears jams and parks actuators without deleting cargo.
- **`M2.5` Legible Goblin Feedback (Visual + Audio + Accessible):** Diegetic torque/tension dial gauges, strained beam creaking/shake under overload, sparks/clunk on blocked stops, distinct audio loops for `Idle`, `Powered`, `Stalled`, and `Blocked`, plus shape/icon status indicators (never color-only).

## Exit Gate

Using identical parts and **no pre-built recipe**, testers build both a **hinged drawbridge** and a **loaded `12 m` freight lift**. Each completes **20 continuous cycles**, halts cleanly on obstruction without tunneling or losing cargo, and recovers exact phase after a mid-cycle save/reload. Both mechanisms run automatically in headless CI.

## Fallback Trigger

If routed dynamic rope physics destabilize winches, represent cables as taut point-to-point pulley segments with rated load checks, tension gauges, and slack/creak visuals.

## Regression Test Added

`test_lift_and_bridge.gd` *(evolves `GW-001` & `GW-002`)* — 20 cycles each + obstruction stall (`<= 2` ticks) + mid-cycle reload → bounded drift, zero cargo loss.
