#!/usr/bin/env bash
# Installs the pinned Godot editor (Linux, runs headless) and export templates.
set -euo pipefail
cd "$(dirname "$0")/.."
VER="$(tr -d '[:space:]' < tools/godot_version.txt)"   # e.g. 4.5.1-stable
BASE="https://github.com/godotengine/godot/releases/download/${VER}"
BIN_DIR="${HOME}/.local/bin"
TPL_DIR="${HOME}/.local/share/godot/export_templates/${VER/-/.}"
TMP="$(mktemp -d)"
mkdir -p "$BIN_DIR"
if ! "$BIN_DIR/godot" --version 2>/dev/null | grep -q "${VER/-/.}"; then
  curl -fsSL -o "$TMP/godot.zip" "${BASE}/Godot_v${VER}_linux.x86_64.zip"
  unzip -q -o "$TMP/godot.zip" -d "$TMP"
  install -m 755 "$TMP/Godot_v${VER}_linux.x86_64" "$BIN_DIR/godot"
fi
if [ "${1:-}" = "--templates" ] && [ ! -f "$TPL_DIR/version.txt" ]; then
  curl -fsSL -o "$TMP/tpl.tpz" "${BASE}/Godot_v${VER}_export_templates.tpz"
  mkdir -p "$TPL_DIR"
  unzip -q -o "$TMP/tpl.tpz" -d "$TMP/tpl"
  cp -r "$TMP/tpl/templates/." "$TPL_DIR/"
fi
rm -rf "$TMP"
"$BIN_DIR/godot" --version
