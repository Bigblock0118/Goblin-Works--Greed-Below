# Keeps the copies of the game on this computer in step with GitHub. Run it from the copy:
#   start   Before a task, in the workshop copy: brings in the newest game.
#   finish  When a task is done, in the workshop copy: tests it with the newest game, then
#           puts it on GitHub's main. Nothing is sent if anything fails.
#   play    In the playable copy: updates it and starts the game.
param([Parameter(Mandatory)][ValidateSet("start", "finish", "play")][string]$Step)

$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$workshop = (Split-Path $root -Leaf) -like "*-BlockDev"

function Stop-Here($why) {
    Write-Host "STOPPED: $why" -ForegroundColor Red
    exit 1
}

function Find-Godot($name) {
    if ($env:GODOT) { return $env:GODOT }
    $found = Get-ChildItem (Join-Path $root "../engine") -Filter $name -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $found) { Stop-Here "No $name in the engine folder beside this one. Set GODOT to its path." }
    $found.FullName
}

function Assert-Clean {
    $branch = git branch --show-current
    if ($branch -ne "main") { Stop-Here "This folder is on '$branch'. Merge the finished task into its main first, then switch to main." }
    if (git status --porcelain) {
        git status --short
        Stop-Here "Some changes are not committed. Commit them, or add them to .gitignore."
    }
}

function Get-Newest {
    git fetch origin
    if ($LASTEXITCODE -ne 0) { Stop-Here "Could not reach GitHub." }
}

function Merge-Newest {
    git merge --no-edit origin/main
    if ($LASTEXITCODE -ne 0) {
        $files = git diff --name-only --diff-filter=U
        git merge --abort
        Stop-Here "The newest game changed the same lines in: $($files -join ', '). Nothing was changed. Run 'git merge origin/main', keep what both sides meant, commit, and try again."
    }
}

function Build-Game($godot) {
    powershell -NoProfile -ExecutionPolicy Bypass -File factory/build.ps1
    if ($LASTEXITCODE -ne 0) { Stop-Here "The Rust library did not build. If a file is in use, close this copy's game." }
    # The import's own exit code says nothing useful. The tests show whether it worked.
    & $godot --headless --path game --import | Out-Null
}

function Test-Game($godot) {
    cargo test --manifest-path factory/Cargo.toml -p factory-rules -p factory-land
    if ($LASTEXITCODE -ne 0) { Stop-Here "The Rust tests failed." }
    # Every copy uses the same save file and port for its tests, so they take turns.
    $turn = New-Object System.Threading.Mutex($false, "GoblinworksTests")
    try { $null = $turn.WaitOne() } catch [System.Threading.AbandonedMutexException] { }
    try { $lines = & $godot --headless --fixed-fps 60 --path game --script res://tests/run_tests.gd | ForEach-Object { "$_" } }
    finally { $turn.ReleaseMutex() }
    if (-not ($lines -contains "RESULT: PASS")) {
        $lines | Select-String "^FAIL|RESULT" | ForEach-Object { Write-Host $_ }
        Stop-Here "The game's tests failed."
    }
}

if ($Step -eq "play") {
    if ($workshop) { Stop-Here "This is the workshop copy. Play from the other one." }
    Assert-Clean
    Get-Newest
    $before = git rev-parse HEAD
    git merge --ff-only origin/main
    if ($LASTEXITCODE -ne 0) { Stop-Here "This copy has work of its own. It should only ever match GitHub." }
    if ($before -ne (git rev-parse HEAD) -or -not (Test-Path game/bin/goblin_factory.dll)) {
        Build-Game (Find-Godot "Godot_v4.8*_console.exe")
    }
    $godot = Find-Godot "Godot_v4.8*_win64.exe"
    Start-Process $godot -ArgumentList "--path", "`"$(Join-Path $root 'game')`""
    exit 0
}

if (-not $workshop) { Stop-Here "This is not the workshop copy. Its folder name ends in -BlockDev." }
Assert-Clean
Get-Newest
if ($Step -eq "start") {
    Merge-Newest
    Write-Host "READY: this copy has the newest game."
    exit 0
}

$godot = Find-Godot "Godot_v4.8*_console.exe"
foreach ($try in 1..3) {
    Merge-Newest
    if ((git rev-list --count origin/main..HEAD) -eq "0") { Stop-Here "There is nothing new to send." }
    Build-Game $godot
    Test-Game $godot
    Assert-Clean  # Importing new scripts and art makes files that belong with them.
    git push origin HEAD:main
    if ($LASTEXITCODE -eq 0) {
        Write-Host "DONE: this work is on GitHub's main."
        exit 0
    }
    # Most likely someone else's work arrived in the meantime, so test again with that.
    Get-Newest
}
Stop-Here "GitHub did not accept the work. Nothing was sent."
