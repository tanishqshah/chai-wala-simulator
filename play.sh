#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

GODOT="${GODOT:-}"
if [ -z "$GODOT" ]; then
  for cmd in godot godot4 /Applications/Godot.app/Contents/MacOS/Godot; do
    if command -v "$cmd" >/dev/null 2>&1 || [ -x "$cmd" ]; then
      GODOT="$cmd"
      break
    fi
  done
fi

if [ -z "$GODOT" ]; then
  echo "Godot 4 was not found in PATH."
  echo "Download Godot 4.8+ from https://godotengine.org/download"
  exit 1
fi

if [ ! -d ".godot/imported" ]; then
  echo "First run detected — importing textures and assets into Godot..."
  "$GODOT" --headless --editor --quit --path .
fi

exec "$GODOT" --path .
