#!/bin/bash
# Reads every script first and stops if one doesn't, so a slip costs seconds. tests/try.sh && tests/g.sh ...
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
E=$("$G" --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error|SHADER ERROR|gd:[0-9]+\)" | sort -u | head -12); [ -z "$E" ] || { echo "$E"; exit 1; }
