#!/bin/sh
# Builds the trial's land for Linux.
set -e
cd "$(dirname "$0")"
cargo build --release --manifest-path rust/Cargo.toml
mkdir -p bin .godot
cp rust/target/release/libtrial_land.so bin/
# Godot 4.8 crashes as it closes if it first finds the library during an import, so list it beforehand.
echo "res://trial_land.gdextension" > .godot/extension_list.cfg
