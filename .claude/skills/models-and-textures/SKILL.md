---
name: models-and-textures
description: Use when making or bringing in a 3D model, texture, material, UI picture, font, sound, music or voice line, or recording where it came from and its licence.
---

# Models, textures, fonts and sounds

`docs/art-style.md` covers the look, part models, new materials and Meshy prompts. The repo is public: only add what may be redistributed, and record it.

**Meshy, ElevenLabs and SpriteCook cost credits. Get the project owner's OK, with the expected cost, before spending any.** Keys come from the environment and never go in a file.

## Limits (`docs/art-style.md`)
- Triangles: under 5,000 for a machine, 1,500 for a prop, 15,000 for a character.
- Scale: one unit is one metre; a goblin is 1.3 m.
- Pivots: a character stands with its feet at the origin, facing -Z. Wheels, drums and jaws are separate meshes with their pivot on the axle.
- Textures: scans are 1024 px albedo, OpenGL normal and packed AO/roughness/metal.
- A part fits its collision box in `factory/rules/src/parts.rs`. Resizable parts are built from pieces, never a generated model.

## Generators: change the script, not its output
| Output | Script |
|---|---|
| `game/art/materials/*.tres` | `art/textures/src/materials.rs`, then `cargo run --release -- <name>` in `art/textures` |
| `game/art/ui/*.png` | `art/ui/make_ui.py` |
| Goblin bodies and recolour masks | `art/goblin/make_body.py`, `make_masks.py` |
| Creature models | `art/creatures/make_beasts.py`, `make_grub.py` |
| `game/art/boulders.glb`, `plants.glb` | `art/rocks/make_boulders.py`, `art/plants/make_plants.py` |
| `game/art/site/*.glb` props | `tools/assets/prep.py` |
| Tree sprays, far pine picture | `art/trees/make_sprays.py`, `bake_far.gd` (needs a window) |
| Creature and weapon sounds (ElevenLabs) | `tools/audio/creature_sounds.py` |
| Footsteps, machines, cues | `tools/audio/foley_sounds.py` |
| Place ambience from recordings | `tools/audio/places.py` |
| Voice lines | `game/audio/voices/generate.py` from `lines.json` |

Parts are built in code in `game/art/models.gd` from `game/art/shapes.gd`. A `game/art/models/<part>.glb` replaces the built one. Every part needs a model.

## Blender without a screen
`sh tools/cloud-setup.sh --blender`, then run your script with the Python it prints (`import bpy`). It can model, unwrap, bake with Cycles on the processor and export `.glb`. Keep Blender scripts beside the other generators in `art/`.

## Record the source and licence
- Textures: `game/art/textures/SOURCES.txt` (asset, page, author, licence; scans are CC0).
- Site props and effect flipbooks: `game/art/site/SOURCES.txt`. The rat: `game/wildlife/rat/SOURCES.txt`.
- Fonts and UI pictures: `game/art/ui/SOURCES.txt` (fonts under the SIL Open Font License, with its text).
- Sounds and music: `game/audio/SOURCES.txt` (source, date, paid plan or CC0).
- Voices: `game/audio/voices/LICENSE.md`. No real person's voice is cloned. Free-plan audio may not be sold.
- Generated models: the tool and prompt in the commit message.

## Finish
- Run `godot --headless --path game --import` and commit the new files with their `.import` files.
- A new sound in `Library.NAMES` also changes the count in `game/tests/run_audio_tests.gd`.
- Show preview pictures before merging (taking-pictures skill). Check the warm-up list (performance skill).
