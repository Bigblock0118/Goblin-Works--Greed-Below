#!/bin/bash
# Runs every game test suite, game/tests/run_*.gd, on Linux. GitHub runs this for each pull request.
#
#   GODOT=/path/to/godot tools/test-game.sh [folder for the logs]
#
# Build the Rust library first, with factory/build.sh. A new suite needs no wiring: name it
# run_<something>.gd and end it with "RESULT: PASS" and exit code 0. Suites run at the same time,
# each with its own save folder, so one that hosts a game needs a port no other suite uses.
set -u
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
logs=${1:-$(mktemp -d)}
mkdir -p "$logs"
logs=$(cd "$logs" && pwd)
saves=$(mktemp -d)
trap 'rm -rf "$saves"' EXIT

# The import's own exit code says nothing useful. The tests show whether it worked.
timeout 300 "$godot" --headless --path game --import > "$logs/import.log" 2>&1

names=()
jobs=()
for suite in game/tests/run_*.gd; do
	[ -e "$suite" ] || { echo "No suites found in game/tests."; exit 1; }
	name=$(basename "$suite" .gd)
	mkdir -p "$saves/$name"
	XDG_DATA_HOME="$saves/$name" timeout 600 "$godot" --headless --fixed-fps 60 --path game \
		--script "res://tests/$name.gd" > "$logs/$name.log" 2>&1 &
	names+=("$name")
	jobs+=($!)
done

failed=0
for i in "${!names[@]}"; do
	name=${names[$i]}
	wait "${jobs[$i]}"
	code=$?
	# Both are needed: a suite that stops early can still exit with 0.
	if [ $code -eq 0 ] && grep -Eq '^([A-Z]+ )?RESULT: PASS\s*$' "$logs/$name.log"; then
		echo "PASS  $name ($(grep -c '^ok ' "$logs/$name.log") checks)"
		continue
	fi
	failed=1
	[ $code -eq 124 ] && why="stopped after 10 minutes" || why="exit code $code"
	echo "FAIL  $name ($why)"
	grep -E '^\s*FAIL|RESULT:|SCRIPT ERROR|Parse Error' "$logs/$name.log" || tail -n 30 "$logs/$name.log"
done
exit $failed
