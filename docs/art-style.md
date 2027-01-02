# Art style

Goblinworks looks **realistic**. Materials come from photo scans or match them, every part has a real modelled shape, and the land is natural ground and rock. Nothing is drawn as a plain cube. The goblins' world is heavy, worn and repaired too many times.

See everything at once by opening `game/art/gallery.tscn` in Godot and pressing F6.

## The rules

1. **No cubes.** A part is built from the pieces it would really have: beams, planks, staves, hoops, bolts. Land has no flat sides or square edges. A box may be a part's collision shape, but never its look.
2. **Goblin-built.** Rough oak, battered copper, forged iron, rope, leather. Nothing is factory-new, perfectly straight or made of plastic, chrome or glass.
3. **Real colors.** Use muted colors that the real material has. No pure black or white, no painted-on highlights or outlines.
4. **Real size.** Every material knows how many metres one tile covers, and textures never stretch. Wood grain follows a part's length, and cut ends show rings.
5. **Material tells you the job.** See the table below. A player should guess what a machine does before reading its label.
6. **Glow means magic.** Only carved runes use the teal glow. Fire and hot metal may glow orange.
7. **Color never carries a machine's state alone.** Idle, powered, stalled and blocked also need motion, shape or an icon, as [Decision 002](decisions/002-building-and-parts.md) says. Each machine carries a signal arm (`game/art/signal_arm.gd`): hanging is idle, raised is working, level and trembling is stalled, swinging is blocked.
8. **Goblins are funny, their world is real.** Give them huge ears, long noses, big hands and slapstick movement, with lifelike skin and clothes. Their usual color is a bright green with pink noses and ears. The machines and land around them stay believable.
9. **No words float in the world.** Names, counts and keys go in the HUD, for the thing under the crosshair. Lettering belongs on boards and signs. `game/tests/tutorial.gd` fails if a label turns to face the camera.
9. **Warm low sun.** `Art.light()` sets the light, sky and haze. Judge new art in that light, not in an editor's grey.

## Light and air

[`daylight.gd`](../game/art/daylight.gd) holds the sun, the sky, the haze and every color they take through the day, and what each graphics quality setting pays for. `Art.light()` adds it to a scene.

- **Sun:** low all day, 20 to 34 degrees up, warm, with energy 2.5. Shade leans blue and light leans gold.
- **Brightness:** keep it subdued. Sky, snow, foam and pale stone stay grey, not white, and `FILL` keeps shadows from going black.
- **Haze:** [`mist.gdshader`](../game/art/mist.gdshader) lays thin blue air over far things and pale mist over low ground, from one setting for the whole valley. Clear materials such as water add it themselves with `haze.gdshaderinc`, so Godot's own fog stays off.
- **Weather:** [`weather.gd`](../game/weather.gd) decides between fair, clear, thick mist and rain from one clock that the host sends to guests. [`daylight.gd`](../game/art/daylight.gd) turns it into light, sky, haze and wet ground, and [`rain.gd`](../game/art/rain.gd) draws the drops, which fall as snow in the Snowfields and stay out from under roofs. Judge art in rain and mist too: `Weather.choose("rain")` keeps one kind.
- **Cliffs:** `land.gdshader` lays one scan of broken rock (`crags`) over every cliff, grey, with the finer `quarry_rock` scan as its grain. Up close its cracks have depth, except on Low.
- **Ground:** roads from `Geo.trails()` get ruts, mud and pools by themselves in `land.gdshader`. [`undergrowth.gd`](../game/art/undergrowth.gd) strews turf, ferns and stones over each chunk, and digging clears them.
- **Forest floor and mud:** [`forest_floor.gd`](../game/art/forest_floor.gd) lets leaves fall under oaks and needles under pines, and gives each biome's roads their own mud color and wetness. Ground that was dug has no leaves. Low leaves the leaves and the mud scan out.
- **Ground edges:** where two kinds of ground meet, the one that stands higher at that spot covers the other, except on Low. Heights are the blue of `<name>_ground.jpg`, made by [`make_ground.py`](../art/ground/make_ground.py).
- **Grass:** it grows in drifts, tall and lush in the middle, short and thin at the edges, with ferns, docks and seed heads between. Blades share the two patterns that tint the turf, so keep `grass.gdshader` and `land.gdshader` in step.
- **Loose rock:** [`Rocks`](../game/art/rocks.gd) has six boulders to bump into and four small stones to strew, all in the stone of the cliffs. Rubble gathers by itself at the top and foot of every cliff.
- **Worked rock:** only the quarry walls (`worked_zone` in `land.gdshader`) show what digging bares: warm and cold beds, broken ledges, crooked iron veins, rows of half drill holes, and damp by the falls. Iron stays dark rust, never orange, so that it can't be taken for a machine's warning colour.
- **Wind:** [`Wind`](../game/art/wind.gd) blows once for everything. Shaders include `wind.gdshaderinc`, and scripts read `Wind.direction` and `Wind.strength` (0.3 is a breeze, 1 a gust).
- **Contact shadows:** Godot's are off. They speckle thin grass with black dots.
- **Trees:** [`trees.gd`](../game/art/trees.gd) grows the spruces and oaks, their stumps and logs, from scanned bark, twigs and leaves. Far pines are flat pictures: run `art/trees/bake_far.gd` after changing a pine.
- **Water:** [`water.gd`](../game/art/water.gd) makes every stream, fall and pool, and [`water.gdshader`](../game/art/water.gdshader) colors it by how deep it is, shows the bed through it and mirrors what stands around it (not on low). Foam gathers by itself wherever water meets rock. Hand its shape to [`water_map.gd`](../game/water_map.gd) as well: [`wading.gd`](../game/wading.gd) then makes it drag, splash, ring and carry a goblin, and water that nobody feels looks like a hologram. Judge it from a goblin's eyes while wading, by day, dusk and night. Give a stream its points and width, and call `wet_banks()` to darken what stands at its edge. In the valley, [`valley_water.gd`](../game/valley_water.gd) runs slopes down in uneven steps and falls down the real cliff, and [`river.gd`](../game/art/river.gd) adds boulders, white wakes and mist. Each river has its own color and murk in `Water.KINDS`: name a new one there.
- **Underground:** [`cave.gd`](../game/art/cave.gd) finds the ground that has land over it. That ground loses its grass and turns wet and grey, and the natural caves get dripstone, rubble and dim fungus. Keep caves dark enough that lamps matter, and light enough to see the floor.
- **Dirt:** [`grime.gd`](../game/art/grime.gd) lays mud, soot, oil and rock dust on the ground. Add a new machine to `Grime.UNDER`, and call `Grime.trodden()` where many feet go.
- **Old works:** the hoists, mine mouths, cranes and tents that stand about are in [`works.gd`](../game/art/works.gd). Keep them off the quarry face, the rim and the brook, where players build.
- **Quality:** Low drops contact shading and light shafts. Medium is the default. High adds reflections, sharper shadows and thicker grass. Keep SDFGI off: it replaces `FILL` and turns shade black.

## What each material is for

| Material | Use it for |
|---|---|
| `oak_beam`, `oak_end` | Structure: beams, posts, frames. `oak_end` goes on cut ends |
| `oak_board` | Single planks and staves: decks, barrels, chests, paddles |
| `oak_planks` | Large flat boarding, such as walls and floors of buildings |
| `iron_plate`, `iron_bar` | Strength: hinges, cutting heads, straps, axles |
| `copper_plate` | Power and pressure: rams, boilers, pipes |
| `brass` | Valuables and instruments: chests, gauges, dials |
| `cut_stone` | Large flat masonry. For stones you see one by one, use `Shapes.stone` with `loose_rock` |
| `furnace_brick`, `embers` | Anything hot, and the fire inside it |
| `quarry_rock`, `grass`, `gravel`, `earth`, `ore_ground` | The land |
| `oak_bark`, `pine_bark` | Living trees, stumps and logs that still have their bark |
| `loose_rock` | Boulders, pebbles and single stones, as grey as the cliffs |
| `iron_ore`, `charcoal`, `iron_ingot` | Goods on belts and in bins |
| `leather`, `rope`, `canvas`, `red_cloth` | Seals, belts, lashings, sails, covers, clothes, faded awnings |
| `spider_silk` | Silk parts and webs |
| `goblin_skin` | Goblins |
| `rune_stone` | Magic industry |

## Goods

Every good is one model in [`items.gd`](../game/art/items.gd). The same mesh lies in scrap piles, rides on belts, is carried by goblins and is pictured in the HUD, so a new good is added there and nowhere else. Tell goods apart by shape first and color second. Keep each one within a third of a metre and a few hundred triangles. An endless seam is drawn as `Items.outcrop()`, a banded ledge, so nobody takes it for loose ore.

## Giving a new part its look

Add a function to [`game/art/models.gd`](../game/art/models.gd) and build the part from the pieces in [`shapes.gd`](../game/art/shapes.gd): `bar` for timber and metal, `turned` for anything round, `pipe`, `hoop`, `rivet` and `stone`. They set the scale, the grain and worn edges for you. Copy a part that is close to yours.

Parts are made with [`worn.gd`](../game/art/worn.gd), which adds more pieces to those: `strap`, `band`, `nut`, `cog` and `coil`. Set `grease` or `soot` before a piece that would have some. It draws all of a part's wood, metal and stone with one material, [`worn.gdshader`](../game/art/worn.gdshaderinc), which rubs edges bright and puts dirt in corners and mud on feet. So a part costs one draw call however much is in it. `embers` and `rune_stone` keep their own and cost one more.

After changing a part, bake it. This works out the shade in its corners, makes simpler shapes for far away, and saves it in `game/art/models/baked/`. Commit those files too. The game's test fails if they are out of date.

```
godot --headless --path game --script res://art/bake_models.gd -- crusher tool_dig
```

Name what to bake after the `--`, or leave it out for everything. Parts that the player can stretch are also made in the game when they have a length that isn't baked, without the shade if they are big. A belt between two machines is put together in [`belt_view.gd`](../game/belt_view.gd) from [`belt_models.gd`](../game/art/belt_models.gd).

To use a model from Meshy or Blender instead, save it as `game/art/models/<part>.glb`. The game then uses it in place of the built one.

The game's test fails if a part has no model or if the model doesn't fit its collision box, which is listed in `factory/rules/src/parts.rs`. A misspelled material shows bright pink. That is what stops a backlog of missing art.

## Menus and the HUD

Everything on the screen is built from the pieces in [`game/art/ui.gd`](../game/art/ui.gd). They are made from the same leather, oak, iron, brass and canvas as the world. A new screen or entry uses them too, and never a `StyleBoxFlat`, a font or a color of its own.

| Piece | Use it for |
|---|---|
| `Satchel` ([`game/menus/satchel.gd`](../game/menus/satchel.gd)) | The goblin's bag: the frame, the five tabs and the line of keys that Pack, Craft, Build, Handbook and Controls share |
| `Satchel.rail(...)`, `Satchel.Pocket`, `Satchel.Sheet` | The three columns of a page in the bag: groups on the left, things in the middle, and on the right a sheet about the one pointed at or chosen |
| `Satchel.need(...)` | One material something takes: how many you have, how many it takes, and where to get more |
| `UiKit.boxed(x, "satchel")` | Any other whole menu: the same dark hide, without tabs |
| `UiKit.boxed(x, "sheet")` | Waxed canvas sewn into a menu, behind more than a line or two of text |
| `UiKit.boxed(x)` or `"tag"` | Short text over the world: stock, what is under the crosshair, key hints |
| `UiKit.boxed(x, "tag_brass")` | A short notice that needs an eye now |
| `UiKit.boxed(x, "paper")` | Words from someone: orders, speech, the tutorial |
| `UiKit.boxed(x, "row")` | One line of a list in a menu |
| `"slot"` and `"slot_on"` | A tray with a picture. The one in use has a brass rim and a pointer |
| `UiKit.button(text)`, `"button_on"` | A plank to press. Brass ends mean chosen |
| `UiKit.slider_row(...)` | A setting with a range |
| `UiKit.heading(text)` | Titles. Use `UiKit.label` for anything with numbers, because the heading typeface has no clear zero |

- **Set the theme once.** Give the top control `theme = UiKit.theme()`, and its buttons, sliders, fields and scroll bars follow.
- **Every page works alike.** Pointing tells, clicking chooses, and the main button is the one with brass ends. Q and E leaf through the pages, and Tab, C and Esc always lead back to the game. Going from page to page never moves the mouse pointer.
- **Keep it dark.** The pieces are darker than the world behind them, and the text stands out by being pale. `LAMP` in the script below sets how bright they all are.
- **Leave the view clear.** HUD pieces stay at the edges and are only as big as their text. The middle belongs to the world.
- **Say it in words too.** `GOOD` and `BAD` only support what the text, a picture or a shape already says.
- **Fit a 1280 x 720 screen.** The game scales up from that size. The tests fail if a screen hangs over its edge.
- **Draw with the script.** [`art/ui/make_ui.py`](../art/ui/make_ui.py) makes every picture from the game's textures, lit by one warm lamp. Add a piece there, list it in `PIECES`, and don't edit the pictures by hand.

## Changing the land

Land starts as solid blocks in `land()` in [`game/geo.gd`](../game/geo.gd), each with a material, a roughness and a rounding. Rust melts them into one worn surface that players can dig, and [`game/art/land.gd`](../game/art/land.gd) adds grass and loose stones. Add new land inside an area as blocks. The ground between areas comes from the lines in `trails()`, so a new road or hill there needs only its points. It gets its shape and materials without any modelling. Let blocks overlap and carry on underground, or a crack opens between them.

## Keeping it fast

The graphics card sets the frame rate, and about three in four of its draw calls are for the sun's shadows.

- **Cut wide things into pieces.** A `MultiMesh` or a mesh is drawn whole or not at all, and again for each step of the shadows. [`Slices`](../game/art/slices.gd) cuts up scattered things and big surfaces without changing how they look.
- **Share corners.** Call `index()` on a `SurfaceTool` after `generate_tangents()` and before `commit()`. Otherwise each triangle has three corners of its own.
- **Give solid meshes a bare copy for shadows.** `Shapes.build()` does this by itself. For others, set `shadow_mesh = Shapes.shadow_of(mesh)` once every surface is in.
- **Use few materials on one model.** Each is a draw call of its own, and up to four more in the shadows.
- **No shadow for what is too small or too far to throw one you can see.**
- **Far plants are [`FarGrowth`](../game/art/far_growth.gd)'s.** Bushes reach 300 m and far grass fills 40 to 150 m. Real grass and small things stop at about 43 m. Cut leaves out by their outline, without blending, and sink what stands on far land by `Ground.FAR_DROP`.
- **Let things come in softly.** Land is made `Ground.REACH` chunks around the player, so what stands on it has to be gone before that distance, or it snaps in. Strewn things grow in one by one with `Undergrowth.growing()`, trees swap with their picture through `Trees.swapped()`, and single objects fade with `Undergrowth.softly()`.
- **Measure it.** Start the game with `-- --benchmark` for frame rates, or `-- --costs` for what each effect costs, on a computer with a real graphics card.

## Adding a new material

1. Check the table first. A new use of an old material is better than a new material.
2. Find a photo scan with a CC0 licence, such as those on [Poly Haven](https://polyhaven.com). Save its color, OpenGL normal and packed AO/roughness/metal maps at 1024 pixels as `game/art/textures/<name>_albedo.jpg`, `_normal.jpg` and `_orm.jpg`, and add it to [`SOURCES.txt`](../game/art/textures/SOURCES.txt).
3. Add one line to `ALL` in [`materials.rs`](../art/textures/src/materials.rs) with its real size in metres and a tint. Several materials can share one scan. If no scan fits, write a `Painted` function instead and keep it lifelike.
4. In `art/textures`, run `cargo run --release -- <name>`. This writes the Godot material.
5. Compare it with its neighbours in the gallery, then commit the images, their `.import` files and the material.

Don't edit the files in `game/art/materials/` by hand. The next run replaces them.

## Models from Meshy and other tools

These tools are best at things that are hard to build from pieces: goblins, creatures, plants, statues and ruins. Anything the player can resize, such as beams and decks, must stay built from pieces, because a generated model stretches.

- **Ask for the style by name.** Start prompts with: *"Realistic medieval goblin machinery, rough weathered oak, aged copper, dark wrought iron straps, hand-forged rivets, worn and repaired many times, muted natural colors, no base."*
- **For goblins, start with:** *"Funny exaggerated medieval goblin, oversized head, huge pointed ears, very long crooked nose, big hands, lifelike bright green skin, worn leather and patched canvas, muted natural colors, not a cartoon, no base."*
- **Use our materials where you can.** Put `oak_beam`, `iron_bar` and the rest on the shape. Use a generated texture for one-piece living things.
- **Keep it light.** Aim for under 5,000 triangles for an imported machine, or 20,000 for one that is baked with simpler shapes, 1,500 for a prop and 15,000 for a character.
- **Keep it to size.** One unit is one metre, and a goblin is 1.3 m tall. A character stands with its feet at the origin and faces -Z. [`goblin.glb`](../game/art/models/goblin.glb) is the example to match.
- **Goblins can be dressed by code.** [`goblin_look.gd`](../game/art/goblin_look.gd) holds the colors and shapes that players can pick, and [`goblin_gear.gd`](../game/art/goblin_gear.gd) builds the hats, eyewear and beards. If `goblin.glb` gets new UVs or paint, run [`make_masks.py`](../art/goblin/make_masks.py) again and copy the averages it prints into `goblin_body.gd`.
- **Goblins have more than one body.** [`goblin_body.gd`](../game/art/goblin_body.gd) lists them, and where hats, sliders and boots fit on each. [`make_body.py`](../art/goblin/make_body.py) gives a plain Meshy model its size, bones, skin color and recoloring masks. Ask Meshy for an A-pose with empty hands, no hat and the same kinds of clothes.
- **Goblins move by code.** [`goblin.gd`](../game/art/goblin.gd) turns the bones to walk, stand and fall. A new goblin body needs the same bone names, upright and unrotated at rest.
- **Split moving parts.** Wheels, drums and jaws are separate meshes with their pivot on the axle.
- **Agree the cost first.** Say how many credits a model takes before spending them, and note the tool and prompt in the commit message.
