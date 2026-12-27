#!/bin/bash
# Shots at the goalie in four parts at once, added up. Usage: tests/leaks.sh [shots in each part]
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); for s in 1 2 3 4; do timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/leaks.gd -- shots=${1:-250} seed=$s show > "$O/$s" 2>&1 & done; wait
grep -hE "went through|nothing there|SCRIPT|Parse" "$O"/*
cat "$O"/* | awk '/^SHOTS/{g+=$4; for(i=1;i<=NF;i++) if($i=="saves") s+=$(i+1)} /went through/{split($0,a,": "); t+=a[2]+0} /nothing there/{split($0,a,": "); n+=a[2]+0} END{printf "LEAKS  goals %d (%.0f%%)  saves %d   through the goalie %d (%.1f%%)   saved by nothing %d (%.1f%%)\n",g,g*100/(g+s),s,t,t*100/g,n,n*100/s}'; rm -r "$O"
