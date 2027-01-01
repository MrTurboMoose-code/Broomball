#!/bin/bash
# Running across, turning back and shooting: how often it goes in. tests/cross.sh [level=medium] [tries per way, 40] [number=value ...]
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
O=$(mktemp -d); L=${1:-medium}; N=${2:-40}; shift 2
for f in 0 1 2 3 4 5; do timeout 100 "$G" --headless --path "${AT:-.}" -s tests/odds.gd -- level=$L part=cross n=$N from=$f "$@" > "$O/$f" 2>&1 & done; wait
grep -hE "SCRIPT|Parse" "$O"/* | sort | uniq -c | head -5
[ -n "$SHOW" ] && grep -h "^CROSS" "$O"/* | sort
grep -h "^CROSS" "$O"/* | awk -v l=$L '{a[$2]+=$6;n[$2]+=$7;d[$2" "$3]+=$6;m[$2" "$3]+=$7; if($2=="spin"&&$6/$7>b){b=$6/$7;w=$3" m out, turned at "$4", shot after "$5}} END{for(k in a) printf "%-7s %-9s %5.1f%%", l,k,100*a[k]/n[k]; print ""; for(k in d) printf "   %s m %.0f%%", k,100*d[k]/m[k]; printf "\n   best way %.0f%%: %s\n",100*b,w}'
rm -r "$O"
