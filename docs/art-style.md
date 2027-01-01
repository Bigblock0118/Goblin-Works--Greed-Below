# Art style

Goblinworks looks **hand-painted over real materials**. Surfaces have true bumps, shine and scale, but their color is laid on in soft brush steps with worn edges and grimy hollows. It should feel heavy, warm and repaired too many times.

See it all at once by opening `game/art/gallery.tscn` in Godot and pressing F6.

## The rules

1. **Goblin-built.** Crooked oak, battered copper, mismatched rivets, rope, leather. Nothing is factory-new, perfectly straight or made of plastic, chrome or glass.
2. **One palette.** Every color comes from [`palette.rs`](../art/textures/src/palette.rs). Shadows lean cool and highlights lean warm. There is no pure black or white.
3. **Real size.** Textures have at least 256 pixels per metre and never stretch, except cut ends, which fit their face. A plank is 25 cm wide on every deck. Wood grain follows a part's length.
4. **Material tells you the job.** See the table below. A player should guess what a machine does before reading its label.
5. **Glow means magic.** Only carved runes use the teal glow. Fire and hot metal may glow orange.
6. **Color never carries a machine's state alone.** Idle, powered, stalled and blocked also need motion, shape or an icon, as [Decision 002](decisions/002-building-and-parts.md) says.
7. **Warm low sun.** `Art.light()` sets the light, sky and haze. Judge new art in that light, not in an editor's grey.

## What each material is for

| Material | Use it for |
|---|---|
| `oak_beam`, `oak_end` | Structure: beams, posts, frames. `oak_end` goes on cut ends |
| `oak_planks` | Anything you stand on or store things in |
| `iron_plate`, `iron_bar` | Strength: hinges, cutting heads, straps, axles |
| `copper_plate` | Power and pressure: rams, boilers, pipes, wheel rims |
| `brass` | Valuables and instruments: chests, gauges, dials |
| `cut_stone` | Built stone: ledges, foundations, grinding machines |
| `furnace_brick` | Anything hot |
| `quarry_rock`, `grass`, `gravel`, `earth`, `ore_ground` | The land |
| `iron_ore`, `charcoal`, `iron_ingot` | Goods on belts and in bins |
| `leather`, `rope`, `canvas` | Seals, belts, lashings, sails, covers, clothes |
| `spider_silk` | Silk parts and webs |
| `goblin_skin` | Goblins |
| `rune_stone` | Magic industry |

## Giving a new part its look

Add one line to `PARTS` in [`game/art/art.gd`](../game/art/art.gd):

```gdscript
"pump": {"face": "copper_plate", "frame": "iron_bar"},
```

`face` covers it, `ends` is the cut across the grain, and `frame` straps its edges. Fixed map pieces go in `PLACES` the same way. The game's test fails if a part or place has no look, and a misspelled material shows bright pink. That is what stops a backlog of missing textures.

## Adding a new material

1. Check the table first. A new use of an old material is better than a new material.
2. Write its function in [`materials.rs`](../art/textures/src/materials.rs) and add it to `ALL`. Say how high, how light, which ramp and how shiny each point is. Wear, grime and brush steps are added for you.
3. In `art/textures`, run `cargo run --release -- pump_enamel` with your material's name. This writes the textures and the Godot material.
4. Open the gallery and compare it with its neighbours. Commit the new images, their `.import` files and the material.

Don't paint over the files in `game/art/textures/`. The next run replaces them.

## Models from Meshy and other tools

Use models for things a box can't be: goblins, gears, tools, the waterwheel, machine bodies, plants and ruins. Keep terrain, beams, decks and anything the player can resize on the tiling materials, because a generated texture stretches when the part does.

- **Ask for the style by name.** Start prompts with: *"Hand-painted stylized medieval goblin machinery, crooked oak beams, battered copper, dark wrought iron straps, mismatched rivets, soft brush strokes, worn edges, muted warm colors."* Give a gallery picture as the style reference where the tool takes one.
- **Use our materials where you can.** Generate the shape without a texture and put `oak_beam`, `iron_bar` and the rest on it. Use a generated texture only for one-piece organic things such as faces, and match its colors to the palette.
- **Keep it light.** Aim for under 5,000 triangles for a machine, 1,500 for a prop and 15,000 for a character.
- **Keep it to size.** One unit is one metre, and a goblin is 1.3 m tall. A machine's model must fit its collision box, listed in `factory/rules/src/parts.rs`.
- **Split moving parts.** Wheels, drums and jaws are separate meshes with their pivot on the axle.
- **Save it as** `game/art/models/<name>.glb`, and note the tool and prompt in the commit message.
