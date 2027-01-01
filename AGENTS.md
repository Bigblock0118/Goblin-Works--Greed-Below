# Working on Goblinworks

For anyone changing the game, person or AI agent. GitHub's `main` is the version that counts.

## Which folder to work in

There may be two clones on a computer, each with its own job:

- **The playable copy** is for playing and testing. Its `main` always matches GitHub's `main`. Don't develop, commit or merge in it. Update it with `git pull --ff-only`, then rebuild.
- **The workshop copy**, in a folder whose name ends in `-BlockDev`, is where local agents work. Commit there and merge into its `main` as often as you like. Nothing in it has to go to GitHub until its owner asks.

If neither folder has been set aside like this, work in the clone you were given. Either way:

- Don't start a new Godot project, run `git init`, or copy the game into another folder.
- Before you start, check that `git remote -v` names this repository, then run `git fetch`. If it has no remote or names another one, you are in a stray copy. Stop and say so.
- If someone else is working in the same clone, use `git worktree add` for a second checkout. Remove it once the branch is merged.
- Both clones share the game's save folder and test port, so run the game's tests in only one at a time.

## Workshop copy

1. Before each task, bring in the latest game: `git fetch`, then `git merge origin/main` into your `main`.
2. Commit each time something works, and before you stop. Never push to GitHub's `main`.
3. When the owner wants the work in the game, push it as one branch and open one pull request into `main`.
4. After it merges, merge `origin/main` again.

## Everywhere else: keep GitHub current

1. Start a branch from the latest `origin/main`. Don't commit to `main` directly.
2. Commit and push each time something works, and before you stop. Work that is only on one computer isn't finished.
3. Open a pull request into `main`. Check its base branch: a pull request into another branch doesn't reach `main`.
4. After it merges, switch the clone back to `main` and pull.

## What the game is built with

Godot 4.8. The factory rules are Rust, in `factory/`. Everything else is typed GDScript, in `game/`. [Decision 001](docs/decisions/001-engine-and-physics.md) has the reasons. Change that decision before you add another engine or language.

[Build the Rust library](factory/README.md) before you open `game/`, and again after pulling changes to `factory/`. That page also has the test commands. Run both before you open a pull request.
