# Builds the trial's land for Windows. Close the trial first if it complains that the file is in use.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
cargo build --release --manifest-path rust/Cargo.toml
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
New-Item -ItemType Directory -Force bin, .godot | Out-Null
Copy-Item rust/target/release/trial_land.dll bin/ -Force
# Godot 4.8 crashes as it closes if it first finds the library during an import, so list it beforehand.
Set-Content -Path .godot/extension_list.cfg -Value "res://trial_land.gdextension" -Encoding ascii
Write-Host "Done. Run: godot --path trials/gw-003"
