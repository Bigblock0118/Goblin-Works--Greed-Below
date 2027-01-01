# Development roadmap

**Planning status.** The product direction is agreed. The sequence, numbers and responsibilities below are proposed for the team to test. No milestone is marked complete. Estimate dates after the first technical trials, using actual team availability. The final readiness review can send any part of the game back for another iteration.

## The order of work

| Stage | Deliverable | Evidence needed to advance |
| --- | --- | --- |
| **M0 · Agree on the prototype** | Three short briefs cover engine risks, building controls and the quarry test. | A person records the technical choice or a bounded comparison, reference hardware, test budgets and prototype scope. |
| **M1 · Build by hand** | First-person test yard, editable beams and decks, precise placement, undo and saving. | Two builders make different platforms. A saved build reloads with the same transforms, joints and material counts. |
| **M2 · Make it move** | Give the same pieces a hinge, adjustable ram, winch, stops, power input and controls. | A drawbridge and a loaded lift each finish 20 cycles, handle an obstruction and recover after reload. |
| **M3 · Automate the quarry** | Mine, crush, smelt and deliver iron through a route the player designs. | Two different layouts each deliver 20 ingots in five minutes unattended with balanced inventories. This is the first complete playable loop. |
| **M4 · Prove a shared world** | Persist terrain edits and moving machines across streamed areas. Run a two-player quarry trial. | After leaving the area, reconnecting and reloading, both players see one terrain state, one machine state and the correct inventory. |
| **M5 · Make expansion worthwhile** | Add editable blueprints, a second resource region and a new mechanical capability. | A new player can explain the next unlock, earn it and retrofit a working line. A teammate can reuse and edit the design. |
| **M6 · Put the factory on wheels** | Reuse assemblies for steering, power, ground contact, onboard cargo and docking. | A player-built hauler takes ore between outposts, unloads and survives a save and reconnect. Decide which larger vehicle to attempt next. |
| **M7 · Test scale and release readiness** | Profile busy factories, protect saves, test accessibility and run independent solo and co-op trials. | The team reviews measurements against agreed budgets, resolves critical defects and records a release, retest or scope decision. |

## What to prove first

- **Technical feasibility.** Compare a moving joint under load, an edited terrain patch and a saved assembly on the same reference machine. Identify risks to co-op and large factories before settling on the engine.
- **Construction feel.** Use one set of pieces to build a bridge and an elevator. Test whether a new player can set a pivot, see the travel path, fix an obstruction and undo a mistake.
- **Factory balance.** Compare a batch lift with an uphill belt on the same quarry. Account for startup, transfer time and fuel.
- **Team decision.** Record the assumptions, agreed targets and a fallback plan before committing to production code.

Keep earlier tests in each new build. See the [quarry test](docs/quarry-test.md) for the first end-to-end goal and the [game outline](docs/game-outline.md) for the scope boundary.

## Production and exploration beyond the quarry

| Discovery | Example chain | What the player can now do |
| --- | --- | --- |
| Oak and iron in the quarry | Logs to charcoal. Ore to crushed ore to ingots to fittings. | Replace hand hauling with powered shafts and a winch. |
| Copper in a flooded gallery and marsh slime | Copper tubing plus a forged rod, treated seals and oil to a hydraulic ram. | Control the stroke of a bridge, press or tipper. |
| Limestone and coal in a mountain seam | Iron, flux and fuel to steel, gears and rails. Slag becomes fill. | Move heavier loads and connect a distant mine. |
| Spider silk in a fungal cavern | Spin silk into braided cable and reinforce a drum. | Lift a load from a shaft that breaks a basic rope's rated limit. |
| Crystals in a ruined workshop | Refine crystal and wind silver into a runic relay. | Control a remote gate without running a shaft across the gorge. |

These chains are design examples. The free-build yard exposes test parts before their campaign recipes exist. The first quarry includes the lifting kit, so the mine never depends on its own output to start.

## Long-term engineering experiments

The goal is a shared set of parts for stationary machines, vehicles and moving factories. Give each experiment a small proof before expanding it.

- **Custom production.** Run the same ore through rollers and a cam-driven hammer. Each method must produce a valid, conserved output with different power and space costs.
- **Automated excavation.** Cut a short gallery, sort the spoil and account for every item before scaling up to a mountain borer.
- **Water engineering.** Divert a local stream through a wheel and sluice. Verify downstream behavior and reload before attempting a connected watershed.
- **Advanced motion.** Test a locomotive, walking rig or lifting envelope only after a loaded hauler can cross a streamed boundary safely. Keep transport, cargo and blueprint rules consistent.

## Decisions and fallback plans

| Question | Evidence to collect | If the cost is too high |
| --- | --- | --- |
| Which engine and physics approach fit the team? | Time one joined structure, a ram under load, an edited terrain patch and a save round trip on the same PC. | Keep rigid groups and controlled joints. Reduce the moving-part budget before cutting free placement. |
| Can terrain and machines stream together? | Cut across a boundary under a loaded lift, leave, return and check anchors and cargo. | Pin active machines and use smaller editable regions. Keep water local to tested basins. |
| Can distant factories keep running? | Compare a loaded line with the same timed inputs outside the active area. Check mass balance and restart. | Simulate quantities at a lower rate beyond view. Retain visible motion nearby. |
| Can players edit a shared mechanism? | Attempt two edits on the same joint, then disconnect during transfer. | Have one authority accept each edit once. Lock just the contested assembly and show the owner. |
| When should content grow? | Compare unaided builds, time to first motion, jams and throughput across two layouts. | Improve tools and feedback before adding another ingredient or biome. |
