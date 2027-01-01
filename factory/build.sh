#!/bin/sh
# Builds the factory for Linux and puts it where the game looks for it.
set -e
cd "$(dirname "$0")"
cargo build --release
mkdir -p ../game/bin
cp target/release/libgoblin_factory.so ../game/bin/
# Godot 4.8 crashes as it closes if it first finds the library during an import, so list it beforehand.
list=../game/.godot/extension_list.cfg
if [ ! -e "$list" ]; then
	mkdir -p ../game/.godot
	echo "res://factory.gdextension" > "$list"
fi
