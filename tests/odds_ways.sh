#!/bin/bash
# Every way of doing a hand pass, the ones that score most first. Usage: tests/odds_ways.sh [level] [goes, 40] [number=value ...]
cd "$(dirname "$0")/.."; G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; O=$(mktemp -d); L=${1:-medium}; N=${2:-40}; shift 2
for k in 0 1 2 3 4 5 6 7 8 9; do timeout 300 "$G" --headless --path . -s tests/odds.gd -- part=ways level=$L n=$N from=$k "$@" > "$O/$k" 2>&1 & done; wait
cat "$O"/* | grep -E "SCRIPT|Parse" -A2 | head -5; cat "$O"/* | grep "^WAYS" | sort -k2 -rn | head -${TOP:-16}
cat "$O"/* | grep "^WAYS" | awk '{s+=$2; n++; b[n]=$2} END{print "all ways together " s/n "%, " n " ways"}'; rm -r "$O"
