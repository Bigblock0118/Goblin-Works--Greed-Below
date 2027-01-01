# Working on Goblinworks

For anyone changing the game, person or AI agent. GitHub's `main` is the version that counts.

## Which folder to work in

There may be two clones on a computer, each with its own job:

- **The playable copy** is for playing and testing. Its `main` always matches GitHub's `main`. Don't develop, commit or merge in it. `tools/goblinworks.ps1 play` updates it, rebuilds it if needed and starts the game.
- **The workshop copy**, in a folder whose name ends in `-BlockDev`, is where local agents work. Unfinished work stays there. Each finished task goes to GitHub's `main`.

If neither folder has been set aside like this, work in the clone you were given. Either way:

- Don't start a new Godot project, run `git init`, or copy the game into another folder.
- Before you start, check that `git remote -v` names this repository, then run `git fetch`. If it has no remote or names another one, you are in a stray copy. Stop and say so.
- If someone else is working in the same clone, use `git worktree add` for a second checkout. Remove it once the branch is merged.
- Both clones share the game's save folder and test port, so run the game's tests in only one at a time.

## Workshop copy

Run these from the workshop folder, on its `main`:

1. Before each task: `powershell -ExecutionPolicy Bypass -File tools/goblinworks.ps1 start`. It brings in the newest game.
2. Do one task at a time. Put new work in new files where you can, and change shared files such as `builder.gd`, `hud.gd`, `view.gd` and `factory/` only as far as the task needs. Commit each time something works.
3. When the task is finished and works, merge it into this folder's `main` and run `powershell -ExecutionPolicy Bypass -File tools/goblinworks.ps1 finish`. It brings in the newest game, builds, runs every test, and puts the work on GitHub's `main` only if all of them pass.
4. If it stops, nothing was sent. Fix what it names and run it again. Don't push any other way, force a push, or change a test to get past it.

## Everywhere else: keep GitHub current

1. Start a branch from the latest `origin/main`. Don't commit to `main` directly.
2. Commit and push each time something works, and before you stop. Work that is only on one computer isn't finished.
3. Open a pull request into `main`. Check its base branch: a pull request into another branch doesn't reach `main`.
4. After it merges, switch the clone back to `main` and pull.

## What the game is built with

Godot 4.8. The factory rules are Rust, in `factory/`. Everything else is typed GDScript, in `game/`. [Decision 001](docs/decisions/001-engine-and-physics.md) has the reasons. Change that decision before you add another engine or language.

[Build the Rust library](factory/README.md) before you open `game/`, and again after pulling changes to `factory/`. That page also has the test commands. Run both before you open a pull request.
