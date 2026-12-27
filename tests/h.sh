#!/bin/bash
# tests/h.sh script.gd args...   Runs one test without a window. Stops at the first script error instead of hanging, and after T seconds (60).
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
L=$(mktemp); S=$SECONDS; timeout "${T:-60}" "$G" --headless $X --path . -s tests/$1 -- --no-settings "${@:2}" > "$L" 2>&1 & p=$!
while kill -0 $p 2>/dev/null; do grep -qE "SCRIPT ERROR|Parse Error" "$L" && { sleep 0.4; kill $p; break; }; sleep 0.2; done
wait $p 2>/dev/null; c=$?; grep -vE "^$|Godot Eng|leaked at exit|still in use|at: cleanup|at: clear" "$L" | head -${N:-40}; rm "$L"; echo "-- $1 ${*:2}: exit $c, $((SECONDS-S)) s"; exit $c
