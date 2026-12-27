#!/bin/bash
# How often the ball is lost, for each minute of carrying it. Usage: tests/losing_it.sh [games]
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); for k in $(seq 1 ${1:-10}); do timeout 110 "$G" --headless --path . -s tests/losing_it.gd -- $k > "$O/$k" 2>&1 & done; wait
grep -hE "SCRIPT|Parse" "$O"/* | head -3
grep -h "^LOSS" "$O"/* | awk '{if($2=="time") t[$3]+=$4; else {c[$2" "$3]+=$4; h[$2]=1}} END{for(w in t) printf "%-11s carried %.0f s\n",w,t[w]; for(x in h){printf "%-11s",x; for(w in t) printf "  %s %.1f a minute (%d)",w,c[x" "w]*60/t[w],c[x" "w]; print ""}}'
rm -r "$O"
