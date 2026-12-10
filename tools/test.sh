#!/usr/bin/env bash
# Runs the GUT suite headless. Extra args are passed to GUT (e.g. -gselect=test_dice).
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
# Import once so class_name scripts are registered.
[ -d .godot ] || "$GODOT" --headless --import --path "$PWD" >/dev/null 2>&1 || true
"$GODOT" --headless -d -s --path "$PWD" addons/gut/gut_cmdln.gd \
  -gdir=res://tests -ginclude_subdirs -gexit "$@"
