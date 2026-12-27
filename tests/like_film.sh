#!/bin/bash
# Our game next to the filmed one, and what it does to goals and shots: eight whole games, about a minute.   tests/like_film.sh [skill] [folder]
cd "$(dirname "$0")/.."; O=${2:-shots/like}; mkdir -p "$O"; G="$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe"
for s in 1 2 3 4 5 6 7 8; do timeout 110 "$G" --headless --path . -s tests/film_like.gd -- seed=$s skill=${1:-medium} > "$O/fl$s.txt" 2>"$O/err$s.txt" & done; wait
grep -h "SCRIPT ERROR" -A2 "$O"/err*.txt | head -6; python tools/video/compare.py research/downloads/game_video/film.json "$O"/fl*.txt | grep "closest\|boards\|within 7\|standing\|whoever\|6 m"
