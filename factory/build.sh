#!/bin/sh
# Builds the factory for Linux and puts it where the game looks for it.
set -e
cd "$(dirname "$0")"
cargo build --release
mkdir -p ../game/bin
cp target/release/libgoblin_factory.so ../game/bin/
