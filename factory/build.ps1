# Builds the factory for Windows and puts it where the game looks for it.
# Close Godot first if it complains that the file is in use.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
cargo build --release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
New-Item -ItemType Directory -Force ../game/bin | Out-Null
Copy-Item target/release/goblin_factory.dll ../game/bin/ -Force
Write-Host "Done. Open the game folder in Godot 4.8."
