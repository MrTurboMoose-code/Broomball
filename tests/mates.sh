#!/bin/bash
# Eight games at once with a stand-in person: where are their teammates, and do their passes arrive? Usage: tests/mates.sh [how many]
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
for s in $(seq 1 ${1:-8}); do timeout 100 "$G" --headless --path . -s tests/${T:-mates}.gd -- $s 2>&1 | grep -E "MATES|SCRIPT|Parse|  at:.*res" & done | awk '/MATES/{r++; for(i=2;i<NF;i++) if($i ~ /^[a-z_]/ && $(i+1) ~ /^-?[0-9.]+$/){ if(!($i in s)) o[++n]=$i; s[$i]+=$(i+1)}} !/MATES/{print} END{printf "AVERAGE of %d  ",r; for(i=1;i<=n;i++) printf "%s %.2f  ",o[i],s[o[i]]/r; print ""}'
