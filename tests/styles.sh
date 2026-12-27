#!/bin/bash
# Forty short games, one way of defending against another. Usage: tests/styles.sh man mixed [skill 0] [skill 1]
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
for s in 1 2 3 4 5 6 7 8 9 10; do timeout 110 "$G" --headless --path . -s tests/styles.gd -- $s "$@" 2>&1 | grep -E "STYLES|SCRIPT|at:" & done | awk -v n="$*" '/STYLES/{for(i=2;i<6;i++)s[i]+=$i; c++} !/STYLES/{print} END{c*=4; printf "%s: goals a game %.1f - %.1f   shots %.1f - %.1f   (%d games)\n", n, s[2]/c,s[3]/c,s[4]/c,s[5]/c,c}'
