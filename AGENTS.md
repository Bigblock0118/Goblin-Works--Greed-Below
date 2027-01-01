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

### If an app gave you your own copy

BlockDevStudio and similar apps give each task a copy, in a folder named after the task, and do the git work themselves. There, ignore the steps above:

1. Only change files in your copy. Don't commit, merge, push, open a pull request, or run `tools/goblinworks.ps1`.
2. Do one task. Put new work in new files where you can, and add checks for it to the tests.
3. Your copy has no built Rust library. Build it if you can run commands. If you can't, say so.
4. When you finish, list what you changed and what you could not test.

The app shouldn't open or merge pull requests for these tasks either, because that would skip the tests below. Once the app adds your work to the workshop folder's `main`, it counts as finished. `tools/goblinworks.ps1 sync` then tests it with the newest game and sends it to GitHub's `main`. It usually runs by itself every 5 minutes, and it also keeps the workshop folder current, so the next task's copy starts from the newest game. If something fails, nothing is sent and `handoff/STATUS.txt` in the workshop folder says what to fix.

### If you can't use git

You can still do a task directly in the workshop folder if you can change files there. `sync` does the git work.

1. Read `handoff/STATUS.txt`. Start only if its first line is `READY` and its "Checked" time is less than 15 minutes ago. Otherwise the folder may be out of date: stop, and ask for `sync` to be run.
2. If `handoff/WORKING.txt` or `handoff/FINISHED.txt` exists, another agent has the folder. Wait. If not, create `WORKING.txt` with your name and the task in its first line. Then read `STATUS.txt` again, and go on only if it still says `READY`. Nothing is updated or sent while your file is there.
3. Do that one task, as above.
4. When it is finished, rename `WORKING.txt` to `FINISHED.txt`. Its first line must say what you changed, because it becomes the description on GitHub. Change nothing after that.
5. The task is done only when `STATUS.txt` says `READY` again and `FINISHED.txt` is gone.
6. If it says `NEEDS WORK`, nothing was sent and your file is called `WORKING.txt` again. Fix what it names (`handoff/log.txt` has the details) and go back to step 4.

Somebody with git has to send a task that changes existing tests, `tools/` or these rules, or that clashes with newer work. If you give up on a task, say so and leave `WORKING.txt` in place, so that half-done work is not sent.

If you can't reach the folder at all, work from the newest `main` on GitHub's website and name the commit you used. Give your changes to somebody who can put them in the workshop folder this way. Until then the task isn't finished.

## Everywhere else: keep GitHub current

1. Start a branch from the latest `origin/main`. Don't commit to `main` directly.
2. Commit and push each time something works, and before you stop. Work that is only on one computer isn't finished.
3. Open a pull request into `main`. Check its base branch: a pull request into another branch doesn't reach `main`.
4. After it merges, switch the clone back to `main` and pull.

## What the game is built with

Godot 4.8. The factory rules are Rust, in `factory/`. Everything else is typed GDScript, in `game/`. [Decision 001](docs/decisions/001-engine-and-physics.md) has the reasons. Change that decision before you add another engine or language.

[Build the Rust library](factory/README.md) before you open `game/`, and again after pulling changes to `factory/`. That page also has the test commands. Run both before you open a pull request.
