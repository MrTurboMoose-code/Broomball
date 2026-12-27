#!/bin/bash
# After player.py: import the new models and smooth the backs of the jerseys. tools/after_models.sh
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
"$G" --headless --path . --import 2>&1 | grep -iE "^ERROR|SCRIPT ERROR"; "$G" --headless --path . -s tools/smooth_backs.gd 2>&1 | grep moved
