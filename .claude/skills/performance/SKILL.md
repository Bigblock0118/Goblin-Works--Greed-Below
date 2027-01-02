---
name: performance
description: Use when adding a particle, effect, weapon, creature, material, shader or sound that first appears during play, when the game stutters or is slow, or before claiming anything about speed.
---

# Performance

## Targets
`ROADMAP.md` ("Reference PC & budgets") and `docs/decisions/001-engine-and-physics.md`: 60 FPS (16.6 ms) at 1080p–1440p on the reference PC named there; physics at most 4.0 ms, terrain remesh 6.0 ms, blueprint stamp 8.0 ms.

## Warm-up
The first drawing of a new material or shape prepares its shader and freezes the game. `game/warm_up.gd` draws one tiny example of each at load. Hiding an example is not enough.

| You add | Do |
|---|---|
| Puff with its own material or mesh | a `_puff(...)` step |
| Particles made by a function (as `SiteFx.flame`) | a `_tiny(...)` step |
| Weapon or thrown thing | its kind in the `ArmsModels.mesh` list |
| Creature with legs | `LegsView.MODELS`, which warm-up reads |
| Other creature, web, odd shape | a `_creature(...)` or `_shape(...)` step |
| Sound loaded on first use | `Library.DEEP` (`game/audio/library.gd`) or a step |

Particles here are `CPUParticles3D`; a warm-up one needs `local_coords` or it shows full size. Reuse materials, and turn shadows off on small particles.

## Measure before and after
On a computer with a graphics card, same settings, before and after the change:
```
godot --path game -- --benchmark "--only=Busy quarry,Creature fight"
godot --path game -- --costs
```
- `--benchmark` times frames and lists the longest ones with what happened in them. Flags are at the top of `game/benchmark.gd`.
- `--costs` (`game/light_costs.gd`) shows what each part of the picture costs the graphics card.
- The first run after a change can stutter more: run twice.
- Windows playtest copies have the same as `.bat` files (`tools/playtest/`).

In a container without a graphics card, pictures and timings can't judge frame rate. `game/tests/run_benchmark_tests.gd` only shows the benchmark runs to the end. Say frame rate is unmeasured.

Keep searches out of `step` (factory-rules skill).
