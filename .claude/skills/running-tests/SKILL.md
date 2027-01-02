---
name: running-tests
description: Use before running any test, to pick which tests a change needs, when a test fails, or when writing a new suite or a test that hosts a game.
---

# Running tests

Build first: `sh factory/build.sh` (a fresh container: `sh tools/cloud-setup.sh`, which cloud sessions start by themselves). After new scripts or art: `godot --headless --path game --import`.

## What to run
| Changed | Run |
|---|---|
| `factory/` rules or land | `cargo test -p factory-rules -p factory-land` in `factory/`, then the game suites |
| `game/` scripts, UI, scenes | the parse check, then the game suites |
| Sounds or voices | the audio suite (and the game suites for voice lines) |
| `game/benchmark.gd` | the benchmark suite |
| Docs only | nothing |
| Before a pull request | Rust tests and every suite |

```
godot --headless --fixed-fps 60 --path game --script res://tests/run_tests.gd            # game
godot --headless --fixed-fps 60 --path game --script res://tests/run_valley_tests.gd     # game
godot --headless --fixed-fps 60 --path game --script res://tests/run_hauling_tests.gd    # game
godot --headless --fixed-fps 60 --path game --script res://tests/run_parse_tests.gd      # every script parses, seconds
godot --headless --fixed-fps 60 --path game --script res://tests/run_audio_tests.gd      # audio
godot --headless --fixed-fps 60 --path game --script res://tests/run_benchmark_tests.gd  # benchmark
GODOT=$(command -v godot) tools/test-game.sh                                             # every suite
```
The suites are `game/tests/run_*.gd`; list them, as there may be more than shown here. A suite passed only if it ends with `RESULT: PASS` and exits 0.

## Rules
- Just before merging, merge the newest `origin/main` into your branch and test again. Two changes that each pass alone can break main together.
- One run at a time on a computer: copies share the save folder and ports. (`test-game.sh` gives its own suites separate save folders, not separate ports.)
- After a failure, re-run only what failed: one suite, or `cargo test -p factory-rules --test history <name>`. Don't repeat a passing full run.
- Never change a test just to get past it.
- Tests write only their own `user://test_*` files (`game/tests/save_safety.gd`).

## New tests
- A new suite is `game/tests/run_<name>.gd`, ending in `RESULT: PASS` and exit code 0. `test-game.sh` picks it up.
- The game checks are split into three suites: `run_tests.gd`, `run_valley_tests.gd` (tutorial, roads, what lives there) and `run_hauling_tests.gd` (rails, haulers, saving under load). Call a new check file from `checks()` in one of them, **never from `_run()`**: the other two inherit `_run()`.
- `tools/goblinworks.ps1 finish` runs only those three, so a check must be called from one of them if it must run there too.

## Ports in use
| Port | Used by |
|---|---|
| 24567 | the game (`Net.PORT`) |
| 24599 | `tests/run_tests.gd` (`checks()`) |
| 24601, 24602 | `tests/review_gates.gd` |
| 24603 | `tests/tutorial.gd` |
| 24613 | `tests/creature_gates.gd` |
| 24615 | `tests/rails.gd`, `tests/haulers.gd`, `tests/riding.gd`, `tests/heavy.gd` (one after the other) |
| 24616 | `tests/creator_saves.gd` |
| 24621, 24622 | `tests/coop_sync.gd` (host, lossy link) |

A new test that hosts takes an unused port. Add it here.
