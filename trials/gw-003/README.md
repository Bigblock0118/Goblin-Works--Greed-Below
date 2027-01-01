# GW-003: smooth land that can be dug anywhere

A small quarry, 64 × 32 × 64 m, where the floor and the 12 m cliff are one solid piece of land. It is separate from the game in [`game/`](../../game/), and nothing there uses it yet. What it has to prove is in [the trial's plan](../../docs/roadmap/m0-spikes.md), and why is in [Decision 004](../../docs/decisions/004-dig-anywhere.md).

## Try it

Build the land once. On Windows, from the repo folder:

```
powershell -ExecutionPolicy Bypass -File trials/gw-003/build.ps1
```

On Linux, run `trials/gw-003/build.sh`. Then import and open it:

```
godot --headless --import --path trials/gw-003
godot --path trials/gw-003
```

Walk with WASD, jump with Space. Keys 1 to 4 pick dig, fill, flatten and ramp. Q and E change the size. Hold the left mouse button to dig. For a ramp, click its start and then its end.

## Test it

```
cargo test --release --manifest-path trials/gw-003/rust/Cargo.toml -p trial-land
godot --headless --fixed-fps 60 --path trials/gw-003 -- --gw003-test
```

The second one passed only if it ends with `RESULT: PASS`. Run nothing else at the same time, because it measures time.

## Results, 2027-01-01

On a 4-core cloud server without a graphics card (Intel Xeon, 2.1 GHz). Times are for the longest tick of each dig, and include the picture, the collision and the physics step that first uses them. Three runs in a row agreed to within about 1 ms. An earlier run, while the server was slower, took up to 8 ms where eight chunks meet, which is why digs are now spread over ticks.

| # | Check | Result |
| --- | --- | --- |
| 1 | Ramp and shaft | Pass. A goblin walks up a 23 degree ramp, 12 m high, and never leaves the ground. A 12 m shaft keeps its walls. |
| 2 | Speed, limit 6 ms | Pass. A 1 m scoop takes 2.1 ms typically and under 2.7 ms in 95% of digs. The ramp changes 16 chunks and its longest tick is 3.7 ms. |
| 3 | Supports | Pass. Digging under two legs of a lift frame warns. Digging under all four pauses it and keeps its cargo. |
| 4 | Loose rock | Pass. Floating pieces up to 64 m³ fall apart and count as dug rock. |
| 5 | Saving | Pass. 100 m of tunnel is 108 KB, or 21 KB compressed, and reloads exactly. |
| 6 | Chunk borders | Pass. There are no holes where eight chunks meet. All eight in one tick take 4.8 to 5.1 ms, and 2.7 ms spread over two. |
| 7 | Co-op digging | Pass. A host, a guest and a player who joined halfway ended with the same land after 200 competing digs. A dig is 15 bytes. |
| 8 | Machines | Pass. Decks, belts and a rising lift are refused or stopped by the land. |
| 9 | Far land | **Half done.** 1 km of hills is 742,000 triangles and 15 MB, and takes 2 s to make on one thread. Drawing it has not been timed, because that needs a graphics card. |

## What it does not show

- **How digging feels.** Someone has to play it.
- **Speed on the reference PC**, and how fast far land draws.
- **Windows and Linux players together.** Digs use whole millimetres and plain arithmetic so that both should get the same land, but only Linux was run.
- **Ore and soil inside the land.** The trial has one material.
- **A hand-made map.** The quarry here comes from a formula. A real map has to be stored as data.

## What we learned

- Collision costs more than the surface. Spreading a dig over two or three ticks solves it. The seams can be open for those ticks.
- What you stand on and what machines are checked against differ by 15 mm typically, and by up to 126 mm at a sharp edge. Flat pads are level to within 20 mm.
- Cutting a tunnel just behind a rock face leaves thin, ragged shells. The pickaxe should clear rock that is too thin.
- Checking a deck that lies on the ground takes about 0.04 ms. That is fine for moving parts, but not for every part every tick.
