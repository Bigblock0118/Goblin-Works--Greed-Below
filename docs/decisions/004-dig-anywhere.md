# Decision 004: Dig anywhere

**Decision date:** 2027-01-01
**Status:** The goal is decided. The method is proposed until trial `GW-003` passes.
**Replaces:** the bounded digging areas in [Decision 001](001-engine-and-physics.md) section 3, and "shrink terrain first" in [Decision 003](003-quarry-and-network.md) section 2
**Related:** [ROADMAP](../../ROADMAP.md) · [M3 Quarry](../roadmap/m3-quarry-vertical-slice.md) · [M4 Shared World](../roadmap/m4-shared-world-and-coop.md)

## What was decided

Players can dig anywhere in the world, not only in marked quarries. The world is one big hand-made map with edges and a bottom, and the quarry, marsh and caverns are placed on it. The first thing to finish is still the quarry, playable with a friend from start to finish.

## What it costs

- **The quarry takes longer.** The prototype's ground has to be replaced before the quarry can be finished, because every rule that touches the ground depends on it: placing parts, belt routes, lifts, collisions and where a miner finds ore.
- **New regions and creatures wait longer.** They need a world that loads in pieces as players move, and that comes after the quarry.
- **Nothing can count on the ground staying put.** A player can undermine any machine, wall or landmark. Each one needs a rule for when its ground goes.
- **Saves and joining grow with digging.** In the trial below, a 100 m tunnel changed about 92 KB of land before compression.
- **Four players can be in four places.** The host must keep the land around each of them loaded.

## Why the prototype's digging can't be stretched to fit

Today, only two small patches can be dug: 60 blocks in the quarry and 32 in the yard. The cliffs and floor are separate fixed boxes. Four things stop this from growing:

1. Every dig rebuilds the list of all blocks. That takes 0.005 ms for 60 blocks and 3 to 5 ms for 43,200 blocks, which would cover one 60 × 60 m site 12 m deep.
2. Every dig also deletes and recreates one collision body for each block on the site.
3. The visible rock is a rough skin over the boxes, so what you see and what you bump into differ. That shows once you dig into a cliff.
4. While anything in the factory moves, co-op sends the whole game state 20 times a second. Every dug block would be in every message.

So replace the ground **before** building the full quarry map. Building the quarry on today's blocks would mean building it twice.

## The proposed method

- **One kind of land.** The ground, cliffs and loose earth become one solid that is stored as distances to the surface, every 0.5 m. Its surface is smooth, and it is both what you see and what you bump into.
- **Small chunks.** The land is split into 8 m cubes. A dig rebuilds only the chunks it touches, off the main thread.
- **Save only what changed.** Untouched land comes from the hand-made map, which every player already has. Saves hold only dug or filled chunks.
- **Rust does the work.** Storing, digging and surfacing the land join the factory rules in [`factory/`](../../factory/). Decision 001 already names this as the first candidate for Rust.
- **The host decides.** A guest asks to dig. The host checks it, then sends the accepted dig to everyone. Players who join later get the changed chunks.
- **Ore is part of the land.** Veins are a material in the ground. The scored quarry test keeps its fixed 60 ore.
- **Support is checked where you dig.** Anything resting on a changed chunk checks its footing. If that fails, it pauses with a warning and keeps its cargo, as the [`GW-003`](../roadmap/m0-spikes.md) anchor rule says.
- **The world has a bottom and edges.** No tool digs through them.

The quarry uses this method from the start, over its whole map. Loading the land in pieces comes later, in M4, and doesn't change how the quarry is stored.

## What was measured

A small Rust trial on 2027-01-01, on a 4-core cloud server, using one thread:

| Work | Time |
| --- | --- |
| Rebuild the surface of one 8 m chunk | 0.06 ms typical, 0.3 ms at worst |
| Work out one chunk of test hills from scratch | 1.0 ms typical, 3.3 ms at worst |

The budget is 6 ms for a rebuild, so making the surface isn't the risk. These are still unmeasured, and `GW-003` must cover them on the reference PC:

- Building the collision shape in Godot, which could cost more than the surface.
- Drawing far land. At full detail, a 1 km square would be about 18 million triangles, so distant land needs simpler shapes.
- Checking machines against smooth land instead of boxes.

## What gives way if it runs too slowly

Cut in this order. Digging anywhere, moving machines and co-op stay.

1. How far away the land keeps full detail.
2. How finely the land is stored: 0.75 m or 1 m instead of 0.5 m.
3. How many creatures are awake at once.
4. The size of the world.

If smooth land fails `GW-003` even in Rust, the fallback is 0.5 m blocks under the same smooth skin. Plain cubes are not an option, because [the art style](../art-style.md) rules them out.
