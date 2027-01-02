#!/bin/sh
# Starts tools/cloud-setup.sh in Claude Code cloud sessions. Everywhere else it does nothing.
# It runs in the background and always succeeds, so a failed setup never stops a session.
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0
[ "$(uname -s)" = Linux ] || exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

log="${TMPDIR:-/tmp}/goblinworks-setup.log"
if sh tools/cloud-setup.sh >"$log" 2>&1; then
	[ -z "${CLAUDE_ENV_FILE:-}" ] || echo "export GODOT=\"$(command -v godot || echo "$HOME/.local/bin/godot")\"" >>"$CLAUDE_ENV_FILE"
	tail -n 1 "$log"
else
	echo "Setting up the game failed, see $log. Run sh tools/cloud-setup.sh to try again."
fi
exit 0
