#!/usr/bin/env bash
# Runs the GUT suite headless. Extra args are passed to GUT (e.g. -gselect=test_dice).
# Exit 0 only if every test passed AND every test script loaded.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
# Import once so class_name scripts are registered.
[ -d .godot ] || "$GODOT" --headless --import --path "$PWD" >/dev/null 2>&1 || true
LOG="$(mktemp)"
# No -d: the debug flag stops at script errors and waits for console input.
timeout "${TEST_TIMEOUT:-600}" "$GODOT" --headless -s --path "$PWD" addons/gut/gut_cmdln.gd \
  -gdir=res://tests -ginclude_subdirs -gexit "$@" < /dev/null 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}
# GUT skips scripts that fail to parse and still exits 0; treat that as failure.
if grep -qE 'Parse Error|Failed to load script|Ignoring script|Could not find script|\[GUT ERROR\]' "$LOG"; then
  echo "tools/test.sh: a test script failed to load or GUT reported an error" >&2
  [ "$status" -eq 0 ] && status=1
fi
rm -f "$LOG"
exit "$status"
