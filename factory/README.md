# The factory's rules

Everything the factory does, in Rust: machines, power, belts, lifts, collisions, digging, blueprints, undo and the player's commands. `game/world.gd` uses it. Why it is in Rust: [Decision 001](../docs/decisions/001-engine-and-physics.md).

## Build it before you open the game

The game needs the built library in `game/bin/`, which is not in the repo. Without it, Godot says it cannot find `GoblinFactory`.

Building requires **Rust 1.85 or newer** (Rust 2024 edition; pinned via `rust-toolchain.toml` at the repo root).

On Windows, install Rust from [rustup.rs](https://rustup.rs) with the Visual Studio C++ build tools it asks for. Then, from the repo folder:

```
powershell -ExecutionPolicy Bypass -File factory/build.ps1
```

On Linux, run `factory/build.sh`. The first build takes a few minutes and later ones a few seconds. Then open `game/` in Godot 4.8.

After pulling new scripts or art, open `game/` in the Godot editor once, or run `godot --headless --path game --import` from the repo folder, before you run the game or its tests. Otherwise Godot can stop with errors such as "Models not declared".

On a fresh Linux container, `sh tools/cloud-setup.sh` installs Godot and a software Vulkan driver, then builds the library. Claude Code cloud sessions run it by themselves (`.claude/settings.json`).

## What is where

- `rules/` holds the rules, with no Godot code in them. Start at `world.rs` (the list of machines), then `commands.rs` (what players can do) and `simulate.rs` (what happens as time passes). Sizes, costs and settings are in `parts.rs`.
- `land/` stores the ground, digs it and works out its surface, which is both what you see and what you stand on. `valley.rs` draws the ground between the areas through the map's roads and tunnels. It knows nothing about Godot. Every computer must get the same land from the same digs, so it only adds, subtracts, multiplies, divides and takes square roots. Functions like `sin` can differ between Windows and Linux.
- `land/src/ahead.rs` works out untouched ground on a thread of its own before a player gets there. `game/ground.gd` asks for it, and makes only the chunks that are ready.
- `rules/src/walk.rs` finds a goblin's way round things. Finding out that there is no way takes thousands of looks, so callers in a frame or a step use `look` or `look_for_way`, which do a part of it each time.
- `rules/src/packs.rs` says whose mined ore is whose, and how much fits in a goblin's arms. The stock holds the total.
- `rules/src/history.rs` is undo and redo. Each entry notes by itself what a command used and made, so a new material only has to be added to the `goods!` list there.
- `rules/src/links.rs` decides what may connect to what by belt, rope or contact, and makes the plain connections for you as you build.
- `rules/src/wiring.rs` works out every link, route and power range once, when the build changes. Keep searches there and out of `step`, which runs 60 times a second.
- `rules/src/spin.rs` works out how fast and which way everything turns: gears, driveshafts, belts and clutches, and what each waterwheel can drive. `rules/src/rods.rs` is the mechanical logic.
- `rules/src/crawl.rs` finds a creature's way over dug ground and around parts. It runs only while one is awake. The creatures themselves are in `game/creatures/`.
- `godot/` is the thin layer that turns Godot's dictionaries into the rules' types and back.

The map itself stays in `game/geo.gd`, and the game hands it to the rules when it starts.

## Test it

In this folder:

```
cargo test -p factory-rules -p factory-land
godot --headless --fixed-fps 60 --path ../game --script res://tests/run_audio_tests.gd
godot --headless --fixed-fps 60 --path ../game --script res://tests/run_tests.gd
godot --headless --fixed-fps 60 --path ../game --script res://tests/run_valley_tests.gd
godot --headless --fixed-fps 60 --path ../game --script res://tests/run_hauling_tests.gd
```

The first needs no Godot and takes seconds. The second checks the audio and voice banks (`AUDIO RESULT: PASS`). The last three are the game's own full test. Each passed only if it ends with `RESULT: PASS`. Run them one at a time on a computer, because they use the same save file.

On Linux, `GODOT=/path/to/godot tools/test-game.sh` from the repo folder runs all of the Godot ones at the same time, each with its own save folder, and stops one that takes 10 minutes. GitHub runs it, and the Rust tests, for every pull request. It picks up any file named `game/tests/run_*.gd`, but `tools/goblinworks.ps1 finish` runs only the last three, so put a check in one of those, or in a file it calls, if it must run in both.
