#!/usr/bin/env bash
# Exports every preset in export_presets.cfg into builds/. Needs the export
# templates: tools/install_godot.sh --templates
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --import --path "$PWD" >/dev/null 2>&1 || true
for spec in "Linux:builds/linux/DeepNet.x86_64" "Windows:builds/windows/DeepNet.exe" \
            "macOS:builds/macos/DeepNet.zip" "Web:builds/web/index.html"; do
  preset="${spec%%:*}"; out="${spec#*:}"
  mkdir -p "$(dirname "$out")"
  echo "== $preset -> $out"
  "$GODOT" --headless --path "$PWD" --export-release "$preset" "$out" < /dev/null
  [ -s "$out" ] || { echo "export failed: $preset" >&2; exit 1; }
done
echo "All builds in builds/"
