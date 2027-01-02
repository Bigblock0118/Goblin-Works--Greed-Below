---
name: coop-checks
description: Use when adding a command, part, material, saved value, creature or anything else players can see or change, or checking multiplayer behaviour, so co-op stays in step.
---

# Keeping co-op in step

The host owns the world. Guests send commands and receive changes back. Start at the comment at the top of `game/net.gd`.

## What reaches guests
- `_delta` (reliable): what was built, removed or paid for.
- `_motion` (unreliable): what moves by itself. Some never arrive.
- `_rest` (reliable): the last value of what stopped changing. Anything sent unreliably needs one.

A new saved collection must be in `_extras_of` (`game/net.gd`) and `apply_net_delta` (`factory/godot/src/lib.rs`).

## Host checks
- Host-only commands go in `HOST_ONLY`.
- Commands aimed at a place or object need a distance check in `_check_guest_reach`.
- The host fills in facts itself, as `_place_crafter` does.
- Edit locks (`claim_edit_lock`) find parts by the keys `id`, `ids`, `from`, `to`, `on`.
- Change the world through commands, never directly from a guest's view code.

## Scenarios to check
- **Two players take the same thing** (pile, chest, ore, worker): the second gets a refusal or nothing, never a copy.
- **Carried ore:** stock is shared, but raw ore is per goblin (`factory/rules/src/packs.rs`). A guest who leaves hands theirs to the host.
- **Assembly locks:** for 3 s (`LOCK_SECONDS`) after one player edits an assembly, another's edit is refused.
- **Disconnect mid-build:** what was built stays; `_on_peer_disconnected` frees their locks.
- **Undo:** only your own actions, and never taking back what others have used. A guest who rejoins has a new peer id.
- **Late join:** the newcomer gets land, machines, stock, carried ore and crew as they are now (`_welcome`).
- **Host saves, reloads or starts another world:** guests follow. Undo history is not part of the save.
- **Tutorial:** the step follows from the world, so a friend's work counts. Its limits (`Tutorial.refusal`) only check the local player's commands.
- **Lost and late packets:** both sides still match once things stop.

## Testing
Host and guest run in one process. Copy from `coop()` in `game/tests/run_tests.gd`, `_coop_security_per_player_undo_and_locks` in `review_gates.gd`, `_with_a_friend` in `tutorial.gd`, or `coop_sync.gd` with `lossy_link.gd`. Ports are in the running-tests skill.
