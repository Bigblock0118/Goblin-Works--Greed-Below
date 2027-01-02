#!/bin/sh
# Runs after Claude edits a file. For a GDScript or Rust file it checks that the code still parses
# or compiles, and says only what is wrong. Where Godot or cargo is missing it does nothing.
# Exit 2 hands the errors back to Claude. Nothing is blocked: the edit has already happened.
file=$(sed -n 's/.*"file_path" *: *"\(\([^"\\]\|\\.\)*\)".*/\1/p' | head -n 1 | sed 's/\\\\/\//g')
[ -n "$file" ] && [ -f "$file" ] || exit 0
# The checkout is found from the file itself, so that a second worktree checks its own copy.
case "$file" in
*/game/*.gd)
	cd "${file%/game/*}" || exit 0
	godot=${GODOT:-$(command -v godot)}
	# Without an import, Godot does not know the project's classes and would report false errors.
	[ -n "$godot" ] && [ -d game/.godot ] || exit 0
	errors=$(timeout 60 "$godot" --headless --path game --check-only --script "res://${file##*/game/}" 2>&1 |
		grep -A1 -E '^(SCRIPT ERROR|ERROR): .*(Parse Error|Compile Error)')
	;;
*/factory/*.rs)
	cd "${file%/factory/*}" || exit 0
	command -v cargo >/dev/null 2>&1 || exit 0
	case "$file" in
	*/factory/land/*) package=factory-land ;;
	*/factory/rules/*) package=factory-rules ;;
	*/factory/godot/*) package=goblin-factory ;;
	*) exit 0 ;;
	esac
	out=$(cd factory && timeout 150 cargo check -q -p "$package" --tests --message-format short 2>&1) && exit 0
	# Errors only: warnings already in the code are not this edit's business.
	errors=$(printf '%s\n' "$out" | grep -E '(^|: )error(\[|:)')
	;;
*) exit 0 ;;
esac

[ -n "$errors" ] || exit 0
printf '%s\n' "$errors" | head -n 20 >&2
exit 2
