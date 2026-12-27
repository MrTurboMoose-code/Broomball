#!/bin/bash
# The new player against one level, thirty short games. Usage: tests/novice.sh easy
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
for s in $(seq 1 ${2:-10}); do timeout 110 "$G" --headless --path . -s tests/novice.gd -- $s $1 2>&1 | grep -E "NOVICE|SCRIPT|at:" & done | awk -v n="$1" '/NOVICE/{for(i=2;i<8;i++)s[i]+=$i; c++} !/NOVICE/{print} END{g=c*3; printf "new player on %s: goals %.1f - %.1f   shots %.1f - %.1f   has the ball %.0f%%   loses it %.0f times   (%d games)\n", n, s[2]/g,s[3]/g,s[4]/g,s[5]/g,s[6]/c,s[7]/g,g}'
