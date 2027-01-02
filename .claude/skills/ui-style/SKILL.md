---
name: ui-style
description: Use when adding or changing a menu, HUD element, prompt, notice, button, font or any on-screen text.
---

# Menus and HUD

The rules and the table of which piece is for what are in `docs/art-style.md`, "Menus and the HUD". Read it.

- Build from `UiKit` (`game/art/ui.gd`): `boxed`, `button`, `label`, `heading`, `slider_row`, `shade`, `theme`. No `StyleBoxFlat`, font or colour of your own. Text colours are the `UiKit` constants.
- A menu with things to choose from uses the pieces in `game/menus/satchel.gd` (`Satchel`, `rail`, `Pocket`, `Sheet`, `need`).
- Set `theme = UiKit.theme()` on the top control.
- Keep it dark, with pale text. HUD stays at the edges and is only as big as its text.
- `heading()` is not for numbers: its typeface has no clear zero.
- `GOOD` / `BAD` colour only supports what words or shapes already say.
- No labels floating in the world. Names, counts and keys go in the HUD for the thing under the crosshair.
- Everything fits 1280 x 720.

## New picture
Add it to `art/ui/make_ui.py` (its `ALL` table) and to `PIECES` in `game/art/ui.gd`. Run `python3 art/ui/make_ui.py <name>` (needs numpy, pillow, scipy). Never edit the PNGs by hand.

## Check
- Add a new screen, panel or tab to `game/tests/ui_look.gd`, which only checks what it lists (the tutorial sheet is `hud.show_tutorial`, given a dictionary). It runs as part of the game suites (running-tests skill).
- Picture it and look (taking-pictures skill, `--hud`).
