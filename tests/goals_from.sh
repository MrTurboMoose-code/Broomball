#!/bin/bash
# Goals that beat a goalie (no empty nets) in whole computer games. tests/goals_from.sh [games] [skill=..] [first=..] [read=..] [number=value ...]
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; O=$(mktemp -d); N=${1:-24}; shift
for k in $(seq 1 $N); do while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-11}" ]; do sleep 0.2; done; timeout 300 "$G" --headless --path . -s tests/goals_from.gd -- seed=$k "$@" > "$O/$k" 2>&1 & done; wait
cat "$O"/* | grep -E "SCRIPT|Parse" | sort | uniq -c | head -4
cat "$O"/* | awk -v n=$N '/^GOAL/{if(/EMPTY/) e++; else {k++; if($3=="0-3"||$3=="3-6") c++}} END{printf "%d games. Past a goalie %.2f a game (%.2f from under 6 m), empty net %.2f\n", n, k/n, c/n, e/n}'; rm -r "$O"
