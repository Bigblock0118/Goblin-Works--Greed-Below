# Builds the factory for Windows and puts it where the game looks for it.
# Close Godot first if it complains that the file is in use.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
cargo build --release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
New-Item -ItemType Directory -Force ../game/bin | Out-Null
Copy-Item target/release/goblin_factory.dll ../game/bin/ -Force
# Godot 4.8 crashes as it closes if it first finds the library during an import, so list it beforehand.
$list = "../game/.godot/extension_list.cfg"
if (-not (Test-Path $list)) {
    New-Item -ItemType Directory -Force ../game/.godot | Out-Null
    Set-Content -Path $list -Value "res://factory.gdextension" -Encoding ascii
}
Write-Host "Done. Open the game folder in Godot 4.8."
