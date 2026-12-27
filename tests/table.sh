#!/bin/bash
# Every team plays every other twice (about a minute). Usage: tests/table.sh
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); for k in $(seq 0 10); do timeout 170 "$G" --headless --path . -s tests/table.gd -- $k 11 > "$O/$k" 2>&1 & done; wait
grep -hE "SCRIPT|Parse" "$O"/* | head -4
grep -h "^GAME" "$O"/* | awk '{n++; a[$2]+=$4-$5; a[$3]+=$5-$4; s[$2]+=$6-$7; s[$3]+=$7-$6; g+=$4+$5; sh+=$6+$7; b+=$8; fd+=$9; gd+=$10; ff+=$11; gf+=$12; if($4>$5){w[$2]++} else if($5>$4){w[$3]++}} END{for(t in a) printf "%s  wins %d of 14  goals %+d  shots %+d\n",t,w[t],a[t],s[t]; printf "GAMES %d  goals %.1f  shots %.1f  broken balls %.2f  big swings: defence %.1f + golf %.1f, forwards %.1f + golf %.1f\n",n,g/n,sh/n,b/n,fd/n,gd/n,ff/n,gf/n}'
rm -r "$O"
