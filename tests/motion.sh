#!/bin/bash
# Only the tests about how people move and hold things, side by side (about a minute). Usage: tests/motion.sh
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); p=()
go() { local n=$1; shift; timeout 100 "$G" --headless --fixed-fps 60 --path . -s "tests/$1" -- --no-settings "${@:2}" > "$O/$n" 2>&1 & p+=($!); }
go 0running running.gd; go 1holds holds.gd; go 2contact moves.gd contact; go 3arms arms.gd seconds=30; go 4broom broom.gd seconds=25 seed=1; go 5falls falls.gd; go 6touch touch.gd seconds=30; go 7tight touch.gd seconds=30 tight; go 8keeper keeper.gd; go 8saves saves.gd; go 9climb climb.gd; go 9party party.gd
bad=0; for x in "${p[@]}"; do wait $x || bad=1; done
for f in "$O"/*; do echo "== $(basename $f)"; grep -vE "^Godot Engine|^$|leaked at exit|at: |still in use|^ok" "$f"; done; rm -r "$O"; [ $bad = 0 ] && echo "MOTION: ALL PASSED" || echo "MOTION: SOMETHING FAILED"; exit $bad
