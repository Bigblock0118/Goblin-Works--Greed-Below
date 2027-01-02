# Keeps the copies of the game on this computer in step with GitHub. Run it from the copy:
#   start   Before a task, in the workshop copy: brings in the newest game.
#   finish  When a task is done, in the workshop copy: tests it with the newest game, then
#           puts it on GitHub's main. Nothing is sent if anything fails.
#   sync    In the workshop copy, for agents that can't use git: sends finished work, or brings in
#           the newest game when there is none. AGENTS.md explains it.
#   auto-on, auto-off
#           In the workshop copy: has Windows run sync every 5 minutes, or stops that.
#   play    In the playable copy: updates it and starts the game.
param([Parameter(Mandatory)][ValidateSet("start", "finish", "sync", "auto-on", "auto-off", "play")][string]$Step)

$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$workshop = (Split-Path $root -Leaf) -like "*-BlockDev"

# The notes that agents without git read and write. Git ignores this folder.
$notes = Join-Path $root "handoff"
$working = Join-Path $notes "WORKING.txt"
$finished = Join-Path $notes "FINISHED.txt"
$tried = Join-Path $notes "last-try.txt"
$log = Join-Path $notes "log.txt"
$script:reporting = $false
$script:testing = $false

# Tells the person at the computer once, since sync usually runs where nobody sees it.
function Show-Problem($detail) {
    $status = Join-Path $notes "STATUS.txt"
    if ((Test-Path $status) -and (Get-Content $status -Raw -Encoding UTF8).Contains($detail)) { return }
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing -ErrorAction Stop
        $note = New-Object System.Windows.Forms.NotifyIcon
        $note.Icon = [System.Drawing.SystemIcons]::Warning
        $note.Visible = $true
        $note.ShowBalloonTip(10000, "Goblinworks: finished work was not sent", $detail.Substring(0, [Math]::Min($detail.Length, 250)), "Warning")
        Start-Sleep -Seconds 10
        $note.Dispose()
    } catch { Write-Host "No notification could be shown." }
}

function Write-Status($state, $detail) {
    if ($state -eq "NEEDS WORK") { Show-Problem $detail }
    New-Item -ItemType Directory -Force $notes | Out-Null
    $version = git log -1 --format="%h, %s"
    Set-Content (Join-Path $notes "STATUS.txt") -Encoding UTF8 -Value @(
        $state, "", $detail, "", "Checked: $(Get-Date -Format 'yyyy-MM-dd HH:mm')", "Game version: $version")
}

function Stop-Here($why) {
    if ($script:reporting) {
        # Back to work in progress, so the same fault isn't tested again until somebody changes something.
        if ($script:testing) { Set-Content $tried "$(git rev-parse HEAD) $(git rev-parse origin/main)" }
        if (Test-Path $finished) { Move-Item $finished $working -Force }
        Write-Status "NEEDS WORK" "$why`r`n`r`nNothing was sent to GitHub."
    }
    Write-Host "STOPPED: $why" -ForegroundColor Red
    exit 1
}

# For trouble that is nobody's fault. Finished work stays marked as finished for the next try.
function Wait-Here($why) {
    Write-Status "WAITING" "$why The next sync tries again."
    Write-Host "WAITING: $why"
    exit 0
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
    if ($LASTEXITCODE -eq 0) { return }
    if ($script:reporting) { Wait-Here "Could not reach GitHub." }
    Stop-Here "Could not reach GitHub."
}

function Merge-Newest {
    git merge --no-edit origin/main
    if ($LASTEXITCODE -ne 0) {
        $files = git diff --name-only --diff-filter=U
        git merge --abort
        Stop-Here "The newest game changed the same lines in: $($files -join ', '). Nothing was changed. Run 'git merge origin/main', keep what both sides meant, commit, and try again."
    }
}

# Shows what a command prints and keeps it, because an agent without git can only read files.
filter Save-Log { Write-Host "$_"; Add-Content $log "$_" -Encoding UTF8 }

function Build-Game($godot) {
    New-Item -ItemType Directory -Force $notes | Out-Null
    Set-Content $log "" -Encoding UTF8
    powershell -NoProfile -ExecutionPolicy Bypass -File factory/build.ps1 2>&1 | Save-Log
    if ($LASTEXITCODE -ne 0) { Stop-Here "The Rust library did not build. If a file is in use, close this copy's game. Details are in handoff/log.txt." }
    # The import's own exit code says nothing useful. The tests show whether it worked.
    & $godot --headless --path game --import | Out-Null
}

function Test-Game($godot) {
    cargo test --manifest-path factory/Cargo.toml -p factory-rules -p factory-land 2>&1 | Save-Log
    if ($LASTEXITCODE -ne 0) { Stop-Here "The Rust tests failed. Details are in handoff/log.txt." }
    # Every copy uses the same save file and port for its tests, so they take turns.
    $turn = New-Object System.Threading.Mutex($false, "GoblinworksTests")
    try { $null = $turn.WaitOne() } catch [System.Threading.AbandonedMutexException] { }
    try {
        foreach ($suite in "run_tests", "run_valley_tests", "run_hauling_tests") {
            $lines = & $godot --headless --fixed-fps 60 --path game --script "res://tests/$suite.gd" | ForEach-Object { "$_" }
            if (-not ($lines -contains "RESULT: PASS")) { break }
        }
    }
    finally { $turn.ReleaseMutex() }
    if (-not ($lines -contains "RESULT: PASS")) {
        $lines | Save-Log
        $failed = @($lines | Select-String "^\s*FAIL|^RESULT|SCRIPT ERROR|Parse Error" | ForEach-Object { "$_" })
        Stop-Here "The game's tests failed in $suite. Details are in handoff/log.txt.`r`n$($failed -join "`r`n")"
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

# What sync must not send by itself: the repository is public, and the rules and tests are what
# check the work. "finish" doesn't ask, because then somebody has looked.
function Find-Risks {
    # Everything since GitHub's version, so that an agent may still correct what it added itself.
    $base = git merge-base HEAD origin/main
    $changes = @(git -c core.quotepath=off diff --cached --no-renames --name-status $base)
    foreach ($change in $changes) {
        $kind, $file = $change -split "`t", 2
        if ($file -match '^(tools/|\.github/|\.claude/|AGENTS\.md$|CLAUDE\.md$)') { "$file holds the rules for this project." }
        elseif ($file -match '(^|/)(\.env[^/]*|[^/]*\.(pem|key|pfx|keystore))$') { "$file looks like a password or key file." }
        elseif ($kind -ne "D" -and (Get-Item -LiteralPath $file -Force).Length -gt 50MB) { "$file is larger than 50 MB." }
    }
    $secret = git diff --cached --no-renames -U0 $base |
        Select-String '^\+.*(-----BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{30}|github_pat_[A-Za-z0-9_]{30}|sk-[A-Za-z0-9_-]{30}|AKIA[0-9A-Z]{16}|AIza[A-Za-z0-9_-]{30}|msy_[A-Za-z0-9]{20})'
    if ($secret) { "It contains something that looks like a password or key." }
    $removed = git diff --cached --no-renames --numstat $base -- "*test*.gd" "*tests*.rs" "*/tests/*" |
        Where-Object { ($_ -split "`t")[1] -ne "0" }
    if ($removed) { "It removes or changes lines in existing tests. Adding new ones is fine." }
}

# Importing makes a small file for each new script and picture. They belong with the work, and
# agents that never open Godot leave them out.
function Save-Imports {
    git add -- "game/*.uid" 2>&1 | Out-Null
    git add -- "game/*.import" 2>&1 | Out-Null
    git diff --cached --quiet
    if ($LASTEXITCODE -ne 0) { git commit --quiet -m "Add the files Godot makes for new scripts and art" }
}

function Sync-Workshop {
    if (Test-Path $working) {
        Write-Host "WAITING: somebody is working here. $(Get-Content $working -TotalCount 1)"
        return $false
    }
    $script:reporting = $true
    $changed = git status --porcelain
    if (Test-Path $finished) {
        $summary = Get-Content $finished -TotalCount 1 -Encoding UTF8
        if (-not $summary) { Stop-Here "FINISHED.txt is empty. Its first line must say what the task changed." }
        if ((git branch --show-current) -ne "main") { Stop-Here "This folder is not on main. Somebody with git has to look at it." }
        if ($changed) {
            git add -A
            $problems = @(Find-Risks)
            if ($problems) {
                git reset --quiet
                Stop-Here "Somebody with git has to look at this task before it is sent:`r`n- $($problems -join "`r`n- ")"
            }
            $message = Join-Path $notes "message.txt"
            [IO.File]::WriteAllLines($message, [string[]](Get-Content $finished -Encoding UTF8))
            git commit --quiet -F $message
            if ($LASTEXITCODE -ne 0) { Stop-Here "Git could not save the work." }
            Remove-Item $message
        }
    }
    elseif ($changed) {
        Stop-Here "There are changes here that no task claims. Whoever made them has to finish them: see AGENTS.md."
    }
    Assert-Clean
    Get-Newest
    if ((git rev-list --count origin/main..HEAD) -eq "0") {
        Merge-Newest
        if (Test-Path $finished) { Remove-Item $finished }
        Write-Status "READY" "This folder has the newest game. A new task can start."
        Write-Host "READY: this copy has the newest game."
        return $false
    }
    $now = "$(git rev-parse HEAD) $(git rev-parse origin/main)"
    if (-not (Test-Path $finished) -and (Test-Path $tried) -and (Get-Content $tried -TotalCount 1) -eq $now) {
        Write-Host "WAITING: this work failed last time and nothing has changed since. See handoff/STATUS.txt."
        return $false
    }
    $problems = @(Find-Risks)
    if ($problems) { Stop-Here "Somebody has to look at this work and then run 'finish':`r`n- $($problems -join "`r`n- ")" }
    if (Get-Process -Name "Godot*" -ErrorAction SilentlyContinue) {
        Wait-Here "Finished work is ready to test, but Godot is open and the tests share its save file."
    }
    $script:testing = $true
    Write-Status "TESTING" "Finished work is being tested. Don't change anything here until this says READY."
    return $true
}

if (-not $workshop) { Stop-Here "This is not the workshop copy. Its folder name ends in -BlockDev." }
if ($Step -like "auto-*") {
    $name = "Goblinworks workshop sync"
    if ($Step -eq "auto-off") {
        Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
        if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) { Stop-Here "Windows did not remove the task '$name'." }
        Write-Host "OFF: finished work is only sent when somebody runs sync or finish."
        exit 0
    }
    # conhost's headless mode keeps a window from flashing up each time.
    $action = New-ScheduledTaskAction -Execute "conhost.exe" -WorkingDirectory $root `
        -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" sync"
    $every = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
    $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
    $task = Register-ScheduledTask -TaskName $name -Action $action -Trigger $every -Settings $settings -Force
    if (-not $task) { Stop-Here "Windows did not accept the scheduled task." }
    Write-Host "ON: Windows runs sync here every 5 minutes while you are signed in."
    exit 0
}

# One of these at a time in a folder. Windows lets go of it when this ends.
$only = New-Object System.Threading.Mutex($false, "GoblinworksWorkshop")
try { $free = $only.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $free = $true }
if (-not $free) { Write-Host "WAITING: this is already running in another window."; exit 0 }
if ($Step -eq "sync" -and -not (Sync-Workshop | Select-Object -Last 1)) { exit 0 }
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
    Save-Imports
    $tested = git rev-parse HEAD
    Test-Game $godot
    Assert-Clean
    if ($tested -ne (git rev-parse HEAD)) {
        Write-Host "More finished work arrived during the tests, so they run again with it."
        Get-Newest
        continue
    }
    git push origin "${tested}:main"
    if ($LASTEXITCODE -eq 0) {
        if ($script:reporting) {
            if (Test-Path $finished) { Remove-Item $finished }
            Write-Status "READY" "The last task passed every test and is on GitHub. A new task can start."
        }
        Write-Host "DONE: this work is on GitHub's main."
        exit 0
    }
    # Most likely someone else's work arrived in the meantime, so test again with that.
    Get-Newest
}
if ($script:reporting) { Wait-Here "GitHub did not accept the work, or new work kept arriving." }
Stop-Here "GitHub did not accept the work, or new work kept arriving. Nothing was sent."
