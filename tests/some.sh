#!/bin/bash
# A few tests side by side, each stopped at its first script error instead of waiting out its time.  tests/some.sh "leagues.gd -- --no-settings" "test_season.gd"      FIX=1 = at 60 steps a second
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); T0=$SECONDS
one() { local L="$O/$1"; shift; timeout "${T:-100}" "$G" --headless ${FIX:+--fixed-fps 60} --path . -s tests/$* > "$L" 2>&1 & local p=$!
	while kill -0 $p 2>/dev/null; do grep -qE "SCRIPT ERROR|Parse Error" "$L" && { sleep 0.5; kill $p 2>/dev/null; break; }; sleep 0.3; done; wait $p; echo "exit $? after $((SECONDS-T0)) s" >> "$L"; }
k=0; for t in "$@"; do k=$((k+1)); one $k $t & done; wait
k=0; for t in "$@"; do k=$((k+1)); echo "== $t"; grep -A3 -E "^FAIL|SCRIPT ERROR|Parse Error|PASSED|FAILED|^exit" "$O/$k" | grep -v "leaked" | head -${N:-14}; done; rm -r "$O"
