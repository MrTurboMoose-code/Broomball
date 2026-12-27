#!/bin/bash
# The short version of mash_net.sh: one clean shot and mashing, on every level. About half a minute
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); k=0
for s in easy medium hard; do for h in "how=one n=${N:-400}" "how=mash n=${N:-200} aim=stick" "how=mash n=${N:-200} every=6"; do k=$((k+1)); (printf "%-32s" "$h"; "$G" --headless --path . -s tests/mash_net.gd -- skill=$s move=in near=2.6 far=3.8 $h "$@" 2>&1 | grep -E "goal|ERR|at:" | cut -c1-120) > "$O/$k" & done; done; wait; cat "$O"/*; rm -r "$O"
