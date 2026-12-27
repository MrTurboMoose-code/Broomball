#!/bin/bash
# Computer against computer, no picture, several games at once. Usage: tests/games.sh [home skill] [away skill] [how many at once] [first seed]
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
"$G" --headless --path . --check-only -s tests/games.gd 2>&1 | grep -E "Parse Error|SCRIPT" -A1 | head -8 | grep . && exit 1
O=$(mktemp -d); N=${3:-6}; S=${4:-1}
for k in $(seq 1 $N); do timeout 110 "$G" --headless --path . -s tests/games.gd -- 1 $((S+k-1)) ${1:-medium} ${2:-medium} > "$O/$k" 2>&1 & done; wait
cat "$O"/* | grep -E " - |BROKEN|SCRIPT|Parse|   at: (.*res)"; grep -h "^TIME" "$O/1"; grep -L "PER GAME" "$O"/* | sed 's/.*/DID NOT FINISH/'
grep -h "^PER GAME" "$O"/* | awk '{for(i=3;i<NF;i+=2){s[$i]+=$(i+1); if(!($i in o)){o[$i]=++n; k[n]=$i}}} END{printf "AVERAGE  "; for(i=1;i<=n;i++) printf "%s %.1f   ",k[i],s[k[i]]/NR; print ""}'
rm -r "$O"
