---
name: factory-rules
description: Use when changing anything in factory/ (Rust rules, land, Godot bindings), including materials, commands, parts, machines, haulers, undo/redo, save data or digging, and when fixing lost or duplicated materials.
---

# Changing the factory

Read `factory/README.md` first. After a change, rebuild with `sh factory/build.sh` (running-tests skill).

## How materials are counted
- Iron: `World::iron_total()` (`rules/src/world.rs`) must stay equal to `ORE`. A new place that holds iron must be counted there.
- Parts: in the campaign, timber, flint, rope, fittings and mechanisms "left" are stock minus the `campaign_cost()` of standing parts, so removing a part gives these back by itself.
- One-off payments (crafts, kits, retrofits, fuel, feeding) are taken from stock and don't come back that way.
- What belts, machines and porters carry is in `rules/src/goods.rs`; every item is in one place. Removing a machine turns its iron into `salvage` and gives other goods back to stock (`apply` in `commands.rs`, `give_back` in `history.rs`).
- Mined raw ore is in a goblin's arms (`rules/src/packs.rs`, `ARMFUL` in a campaign); the stock holds the total.

## Conservation checklist
Check each one your change touches, counting stock, machines, workers and chests before and after.
- [ ] Craft: inputs leave once, outputs arrive once, iron pulled from nearby chests is recorded.
- [ ] Dismantle: what comes back, including goods inside the machine and what was paid to strengthen it.
- [ ] Refused command: nothing at all changed.
- [ ] Undo then redo: same totals, and refused if the materials have since been used.
- [ ] Porters (baskets, `rules/src/porters.rs`) and haulers: pick-up removes, delivery adds, nothing vanishes if the route or part goes.
- [ ] Full output or destination: the machine or porter waits and keeps the goods.
- [ ] Save, reload, carry on: same totals, including goods in transit.

Every confirmed bug gets a regression test in `rules/tests/`. `random_history.rs` checks iron, refusals and undo over random play: add a new command there.

## Undo and redo (`rules/src/history.rs`)
- Stock changes are noted automatically, but only for names in the `goods!` list.
- Anything else a command changes needs a `WorldDelta` field and its reverse in `step_action`.
- History is per player and must not undo another player's work.

## Save data
A new stock field: `Stock` and `Save::default()` in `rules/src/world.rs`, `goods!`, then `write_stock` and `read_stock` in `godot/src/convert.rs`.
A new `State` or `Worker` field needs its own write and read in `convert.rs`.
A new saved collection also needs `read_save` there, `apply_net_delta` and `mirror_extras` in `godot/src/lib.rs`, and `_extras_of` in `game/net.gd`.
- Old saves must load: read new keys with a default. `read_save` rejects any other `VERSION`, so don't bump it to add a field.

## Determinism and speed
- Every computer must work out the same land: in `land/` only `+ - * /` and square root.
- `step` runs 60 times a second. Search once per build change (`rules/src/wiring.rs`). In a frame or step use `look` / `look_for_way` (`rules/src/walk.rs`).
