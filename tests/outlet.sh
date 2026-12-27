#!/bin/bash
# Goalie throws in whole computer games, eight at once, added up. tests/outlet.sh [first seed]
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"; O=$(mktemp -d)
for k in 0 1 2 3 4 5 6 7; do timeout 115 "$G" --headless --path . -s tests/outlet.gd -- games=1 seed=$((${1:-1} + k)) > $O/$k 2>&1 & done; wait
cat $O/* | grep "SCRIPT\|Parse" | head -3; cat $O/* | grep OUTLET | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+$/) {n++; s[i]+=$i}; c++; l=$0} END{split(l,w," "); for(i=1;i in w;i++) printf "%s ", (w[i] ~ /^[0-9]+$/ && !(w[i-1]=="within")) ? s[i] : w[i]; print "(" c " games)"}'; rm -r $O
