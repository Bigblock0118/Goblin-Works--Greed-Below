# Goblinworks · Greed Below

*Questionable engineering. Unlimited possibilities.*

Goblinworks is a first-person factory sandbox about a goblin miner who would rather build a machine than carry another basket of ore. Play solo or with friends, carve into a medieval fantasy landscape and turn a handful of timber, metal and rope into a working factory.

A platform can become a drawbridge, a freight elevator or eventually the bed of a player-built hauler. The aim is to give players a clear industrial goal and let them invent the solution.

## Project status

Development is moving to Rust and Bevy. The first desktop build runs a freight lift in a 3D quarry. Fit the deck, load ore at the bottom, and ride it 12 metres to the crusher and furnace. The furnace uses two crushed ore and one charcoal per ingot.

## Run the quarry

Install stable Rust with Cargo and a native C/C++ linker. On Linux the desktop build uses X11 (or XWayland) and a graphics driver supported by wgpu. From the repository root run:

```sh
cargo run --locked
```

Press **B** to fit the deck. Tap **E** at the bottom to mine and load up to four ore. **Space** sends the lift to the opposite stop. Cargo unloads at the rim and the crusher and furnace run automatically. Use **Tab** to ride or view the yard, **Left/Right** to turn and **R** to reset.

After fitting the deck, press **P** for the five-minute powered contract. This starts a fresh run with 60 ore and 30 charcoal. The miner fills the lower hopper and the lift shuttles full loads automatically. Deliver at least 20 ingots before the clock stops. The readout tracks ore on both sides of the lift, cargo, fuel and output.

Run `cargo test --locked` to check lift travel, resource conservation and the delivery target. The previous Godot ride trial is in `trials/gw-001`. The `m5-prototype` branch also contains free building, terrain editing, blueprints and co-op. These systems and the alternate quarry ramp route are future Rust porting work. This build uses a preset lift and kinematic ride camera.

## Design documents

- [Game outline](docs/game-outline.md) covers the core loop, building freedom and scope.
- [Development roadmap](ROADMAP.md) tracks eight proposed milestones and the evidence needed for each.
- [The Goblin Quarry](docs/quarry-test.md) describes the first playable factory challenge and how to test it.

Start the review with one question. Can two players solve the same job in genuinely different ways using the same kit?
