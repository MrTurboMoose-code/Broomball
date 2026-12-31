#!/bin/bash
# After player.py: import the new models and smooth the backs of the jerseys. tools/after_models.sh
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
"$G" --headless --path . --import 2>&1 | grep -iE "^ERROR|SCRIPT ERROR"; "$G" --headless --path . -s tools/smooth_backs.gd 2>&1 | grep moved
