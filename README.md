# Goblinworks · Greed Below

*Questionable engineering. Unlimited possibilities.*

Goblinworks is a first-person factory sandbox about a goblin miner who would rather build a machine than carry another basket of ore. Play solo or with friends, carve into a medieval fantasy landscape and turn a handful of timber, metal and rope into a working factory.

A platform can become a drawbridge, a freight elevator or eventually the bed of a player-built hauler. The aim is to give players a clear industrial goal and let them invent the solution.

## Project status

Early design and prototyping. All five `M0` baseline decisions are locked (2026-12-31), and the first technical trial ([`trials/gw-001/`](trials/gw-001/), PR #2) passes its headless elevator ride test on Godot 4.8 + Jolt. The title is provisional. The features described here are goals for development. An early prototype is in [`game/`](game/): free building, moving machines, the quarry, digging, blueprints and co-op, with modelled machines and photo-scanned materials. There is no release or announced date yet.

The game runs in Godot 4.8, with its factory rules in Rust. [Build the factory](factory/README.md) once before you open the prototype.

Read [Working on Goblinworks](AGENTS.md) before you change anything.

## Design documents

- [Art style](docs/art-style.md) sets the look, and how to texture anything new.
- [Game outline](docs/game-outline.md) covers the core loop, building freedom and scope.
- [Development roadmap](ROADMAP.md) says what we finish first, and indexes the locked baseline, architectural spine, milestones and regression test ladder.
- **Decision briefs:** [001 Engine & Physics](docs/decisions/001-engine-and-physics.md), [002 Building & Parts](docs/decisions/002-building-and-parts.md), [003 Quarry & Network](docs/decisions/003-quarry-and-network.md), and [004 Dig Anywhere](docs/decisions/004-dig-anywhere.md).
- **Milestone plans & trials:** [M0](docs/roadmap/m0-spikes.md) (incl. `GW-001`–`GW-005`), [M1](docs/roadmap/m1-build-by-hand.md), [M2](docs/roadmap/m2-make-it-move.md), [M3](docs/roadmap/m3-quarry-vertical-slice.md), [M4](docs/roadmap/m4-shared-world-and-coop.md), [M5](docs/roadmap/m5-progression-and-blueprints.md), [M5b](docs/roadmap/m5b-something-lurks-below.md), [M6](docs/roadmap/m6-vehicles-and-docking.md), and [M7](docs/roadmap/m7-scale-and-release.md).
- [The Goblin Quarry](docs/quarry-test.md) describes the first playable factory challenge and how to test it.

Start the review with one question. Can two players solve the same job in genuinely different ways using the same kit?
