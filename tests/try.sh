#!/bin/bash
# Reads every script first and stops if one doesn't, so a slip costs seconds. tests/try.sh && tests/g.sh ...
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
E=$("$G" --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error|SHADER ERROR|gd:[0-9]+\)" | sort -u | head -12); [ -z "$E" ] || { echo "$E"; exit 1; }
