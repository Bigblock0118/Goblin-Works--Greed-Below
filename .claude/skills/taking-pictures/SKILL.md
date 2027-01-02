---
name: taking-pictures
description: Use when you need screenshots of the game (showing an art or UI change, checking how something looks), especially in a Linux container without a graphics card.
---

# Taking pictures

Set up a fresh Linux container with `sh tools/cloud-setup.sh` (cloud sessions start it by themselves). **After pulling, before any picture:** `sh factory/build.sh`, then `godot --headless --path game --import`. A stale library shows up as script errors about missing methods, and a fresh checkout needs the import.

Render with `forward_plus`: it matches the real game better than `gl_compatibility`. `--headless` draws nothing.

Without a graphics card one view takes 3 to 5 minutes. Give commands a long `timeout`.

## One view of your own: `shot.gd`, beside this file
From the repo folder:
```
XDG_DATA_HOME=$(mktemp -d) timeout 590 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
  --rendering-method forward_plus --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 \
  --script "$PWD/.claude/skills/taking-pictures/shot.gd" -- \
  --out=/tmp/quarry.png --feet=200,0.1,14 --look=200,8,-14
```
- Optional: `--time=0.45` (time of day, 0 to 1), `--hud`, `--frames=160`.
- Keep `--frames` at 160 or more. Sooner, far coarse land can show as green slabs.
- It runs in the sandbox. The temporary `XDG_DATA_HOME` keeps the player's saves and settings out of it.
- "Invalid Task ID" errors and leak warnings in the log did not stop the picture. Check for "Saved".

## The built-in tour
```
XDG_DATA_HOME=/tmp/tour timeout 590 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
  --rendering-method forward_plus --audio-driver Dummy -- \
  --benchmark --pictures --windowed --quality=low "--only=Yard,Quarry"
```
- Place names are `PLACES` and `CLOSE_UPS` in `game/benchmark.gd`.
- The window stays open afterwards, so `timeout` ends it (exit 124 is expected).
- Pictures: `/tmp/tour/godot/app_userdata/Goblinworks - Greed Below/benchmark-results/pictures_<time>/`.
- It waits by seconds, not frames, so look hard at distant land.

## Menu and HUD screens
To picture many screens quickly, draw the 3D view once, show that image in a `TextureRect` on a low `CanvasLayer`, set `root.disable_3d = true`, then save each screen.

## Judging
- Open every picture before saying it works. Take the same view before and after.
- Compare with `docs/art-style.md`: darker not brighter, low warm sun, grey sky, mist, natural colours, no harsh straight lines, no labels floating over objects.
- Art changes need preview pictures shown before merging.
- These pictures say nothing about frame rate (performance skill).
