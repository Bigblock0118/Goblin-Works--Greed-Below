#!/bin/sh
# Gets a fresh Linux container (Ubuntu or Debian) ready to test the game and take pictures of it:
# Godot, a software Vulkan driver, a virtual screen and the factory library. Safe to run again: it
# only does what is missing, apart from the library build, which cargo skips when nothing changed.
#
#   sh tools/cloud-setup.sh             what the tests and pictures need
#   sh tools/cloud-setup.sh --blender   also Blender without a screen (about 1 GB), for model scripts
set -eu
cd "$(dirname "$0")/.."

[ "$(uname -s)" = Linux ] || { echo "cloud-setup.sh is for Linux containers only."; exit 1; }

# One run at a time: the session hook may still be going when someone starts this by hand.
cache="${XDG_CACHE_HOME:-$HOME/.cache}/goblinworks"
mkdir -p "$cache"
if command -v flock >/dev/null 2>&1; then
	exec 9>"$cache/setup.lock"
	flock 9
fi

root() {
	if [ "$(id -u)" = 0 ]; then "$@"; else sudo -n "$@"; fi
}

missing=""
for package in mesa-vulkan-drivers libvulkan1 xvfb xauth unzip curl; do
	dpkg -s "$package" >/dev/null 2>&1 || missing="$missing $package"
done
if [ -n "$missing" ]; then
	echo "Installing:$missing"
	# A broken extra source must not stop the install from the others.
	root apt-get update -qq || true
	# shellcheck disable=SC2086
	root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends $missing
fi

# The same version GitHub tests with.
version=$(sed -n 's/^ *GODOT_VERSION: *//p' .github/workflows/game-tests.yml | head -n 1)
[ -n "$version" ] || { echo "No GODOT_VERSION in .github/workflows/game-tests.yml."; exit 1; }
godot="$cache/Godot_v${version}_linux.x86_64"
if [ ! -x "$godot" ]; then
	echo "Getting Godot $version"
	zip="Godot_v${version}_linux.x86_64.zip"
	from="https://github.com/godotengine/godot/releases/download/${version}"
	(
		cd "$cache"
		curl -sSfL --retry 3 -o "$zip" "$from/$zip"
		curl -sSfL --retry 3 -o SHA512-SUMS.txt "$from/SHA512-SUMS.txt"
		grep -F "  $zip" SHA512-SUMS.txt | sha512sum --check --strict --quiet
		unzip -oq "$zip"
		rm "$zip"
	)
fi
if [ -w /usr/local/bin ]; then bin=/usr/local/bin; else bin="$HOME/.local/bin"; fi
mkdir -p "$bin"
ln -sf "$godot" "$bin/godot"

if command -v cargo >/dev/null 2>&1; then
	sh factory/build.sh
	# The import's own exit code says nothing useful, as in tools/test-game.sh.
	timeout 300 "$godot" --headless --path game --import >"$cache/import.log" 2>&1 || true
else
	echo "No cargo, so the factory library was not built. Install Rust from rustup.rs, then run this again."
	exit 1
fi

# Blender as a Python module, in its own environment. Run a model script with the python it prints.
if [ "${1:-}" = --blender ]; then
	venv="$cache/blender"
	if ! "$venv/bin/python" -c "import bpy" >/dev/null 2>&1; then
		python3 -m venv "$venv"
		"$venv/bin/pip" install -q bpy
	fi
	echo "Blender: $venv/bin/python your_script.py (import bpy)"
fi

echo "Ready. Godot $version is '$bin/godot'. Tests: GODOT=$godot tools/test-game.sh"
