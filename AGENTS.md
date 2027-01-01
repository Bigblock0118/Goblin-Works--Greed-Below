# Working on Goblinworks

For anyone changing the game, person or AI agent. This repository is the only copy of the game that counts.

## One copy

- Work in the existing clone of this repository. Don't start a new Godot project, run `git init`, or copy the game into another folder.
- Before you start, check that `git remote -v` names this repository, then run `git fetch`. If it has no remote or names another one, you are in a stray copy. Stop and say so.
- If someone else is working in the clone, use `git worktree add` for a second checkout. Remove it once the branch is merged.

## Keep GitHub current

1. Start a branch from the latest `origin/main`. Don't commit to `main` directly.
2. Commit and push each time something works, and before you stop. Work that is only on one computer isn't finished.
3. Open a pull request into `main`. Check its base branch: a pull request into another branch doesn't reach `main`.
4. After it merges, switch the clone back to `main` and pull.

## What the game is built with

Godot 4.8. The factory rules are Rust, in `factory/`. Everything else is typed GDScript, in `game/`. [Decision 001](docs/decisions/001-engine-and-physics.md) has the reasons. Change that decision before you add another engine or language.

[Build the Rust library](factory/README.md) before you open `game/`, and again after pulling changes to `factory/`. That page also has the test commands. Run both before you open a pull request.
