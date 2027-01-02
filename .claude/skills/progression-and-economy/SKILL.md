---
name: progression-and-economy
description: Use when changing the tutorial, campaign opening, tool or kit unlocks, recipes, part or kit costs, resource sources, carry limits, the starting yard, or its helper goblins and lines.
---

# Progression and economy

## Files that change together
Start at `game/tutorial.gd`: `STEPS` in order, each done when the world shows it.

| What | Where |
|---|---|
| Steps, text, needle, part costs repeated as `TIMBER` | `game/tutorial.gd` |
| Tool limits before the camp, ditch and bridge gates | `game/tutorial.gd` (`refusal`, `gate_open`), `game/art/tutorial_yard.gd` |
| Skipping the tutorial | `Tutorial.skip` (`PILES`, recipes), `start_past_tutorial` in `game/main.gd`, `SkipTutorial` in `factory/rules/src/commands.rs` |
| Tools from crafting, saving progress | `game/builder.gd`: `_sync_tools_from_stock`, `export_session` and its reader; `Tutorial.restore` |
| Helpers, their walks, scrap piles (ids match `PILES`) | `game/view.gd` (`_place_scraps`, `_yard_grizzle`) |
| Ground of the route | `game/geo.gd` |
| Campaign rules | `factory/rules/src/commands.rs` (`gated`) |
| Workbench kit list | `game/menus/workbench_menu.gd` (`KITS`) |
| Lines (named in `STEPS`) | `game/audio/voices/lines.json`, one `.ogg` each (recording costs credits: models-and-textures skill) |

Tests: `game/tests/tutorial.gd` (played by `player_bot.gd`), `review_gates.gd`, `slapstick.gd`, `ui_look.gd`, `save_safety.gd`, `factory/rules/tests/factory.rs`.

## Where the numbers really are (`factory/rules/src/`)
- `recipes.rs`: `CRAFT_RECIPES` (hand, workbench, anvil), `RECIPES` (machines), `RESOURCES`.
- `parts.rs`: `campaign_cost`, `kit_cost`, `Kind::kit`, `ORE`, `SILK_COST`, `IRON_COST`.
- `packs.rs`: `ARMFUL`.

Read costs from these. Never invent them from memory or from the design docs.

## Check after a change
- [ ] For every mandatory step and input, name what yields it in a gated campaign, with the tools, stations and kits unlocked by then.
- [ ] Count finite sources (each scrap pile is gathered once; `ORE` is fixed): enough for all mandatory costs, with spare.
- [ ] No softlock: after spending on the wrong thing first, removing parts or filling both arms, the player can still finish (factory-rules skill).
- [ ] No bypass: a tool, menu, key or co-op guest does not skip a step or grant what should be earned. Helpers only talk; crafting grants tools.
- [ ] A friend's work and an old save land on a sensible step (`done`, `LANDMARKS`, `_skips`, `restore`). Sandbox stays fully unlocked (`unlock_sandbox_tools`).

Don't change the design to make a check pass. Report the problem and the options.
