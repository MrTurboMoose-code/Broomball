#!/bin/bash
# Several ways of mashing Shoot at the net, side by side. tests/mash_net.sh [skill=hard] [n=200] [any number from balance.json=...]
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); k=0
for v in "move=chase" "move=stand near=2.6 far=3.2" "move=in near=2.6 far=3.8" "move=in near=2.6 far=3.8 aim=stick" "move=in near=2.6 far=3.8 low=0.9 high=1.2" "move=in near=2.6 far=3.8 every=6 aim=stick" "alone move=in near=2.6 far=3.8 aim=stick" "how=one near=2.6 far=3.8 aim=stick"; do k=$((k+1)); (printf "%-46s" "$v"; timeout 280 "$G" --headless --path . -s tests/mash_net.gd -- skill=medium n=200 $v "$@" 2>&1 | grep -E "goal|ERR|at:") > "$O/$k" & done; wait; cat "$O"/*; rm -r "$O"
