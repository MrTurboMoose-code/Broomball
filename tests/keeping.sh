#!/bin/bash
# What goalies do, over many computer games. Usage: tests/keeping.sh [games] [number=value ...]      AT=folder of another copy of the game to compare with
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
O=$(mktemp -d); N=${1:-24}; shift
for k in $(seq 1 $N); do while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-10}" ]; do sleep 0.2; done; timeout 300 "$G" --headless --path "${AT:-.}" -s tests/keeping.gd -- games=1 seed=$k "$@" > "$O/$k" 2>&1 & done; wait
cat "$O"/* | grep -E "SCRIPT|Parse|at: .*res:" | sort | uniq -c | head -8
cat "$O"/* | grep "^KEEPING" | awk '{for(i=2;i<NF;i+=2){k=$i; if(!(k in s)) o[++m]=k; if(k=="most"||k=="far") {if($(i+1)>s[k]) s[k]=$(i+1)} else s[k]+=$(i+1)}} END{g=s["games"]; printf "%d games. Each: ", g; for(i=2;i<=m;i++) {k=o[i]; printf "%s %.2f  ", k, (k=="most"||k=="far")?s[k]:s[k]/g} printf "\n   stopped %.1f%%   held on average %.2f s   broom %.0f%% of saves\n", 100*(1-s["goals"]/s["shots"]), s["held_s"]/s["holds"], 100*s["by_broom"]/s["saves"]}'
rm -r "$O"
