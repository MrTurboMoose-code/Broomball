#!/bin/bash
# Eight short games at once: do teammates get open? Usage: tests/open.sh [defence] [person]
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
for s in 1 2 3 4 5 6 7 8; do timeout 100 "$G" --headless --path . -s tests/open.gd -- $s ${1:-mixed} $2 2>&1 | grep -E "OPEN|SCRIPT|at:" & done | (if [ -n "$SHOW" ]; then tee /dev/stderr; else cat; fi) | grep OPEN | grep -oE "[0-9.]+" | awk '{s[(NR-1)%13]+=$1} END{n=NR/13; printf "'"$1 $2"' AVERAGE still %.0f (%.0f %.0f %.0f) long %.1f  somebody open %.0f (%.0f %.0f %.0f) mates open %.2f  goals %.1f shots %.1f offside %.1f\n", s[0]/n,s[1]/n,s[2]/n,s[3]/n,s[4]/n,s[5]/n,s[6]/n,s[7]/n,s[8]/n,s[9]/n,s[10]/n,s[11]/n,s[12]/n}'
