#!/bin/bash
# How often each kind of shot goes in, many at once. Usage: tests/odds.sh "medium hard" "hand near far" [shots per kind, 600] [number=value ...]      AT=folder of another copy to compare with
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
O=$(mktemp -d); L=${1:-medium}; P=${2:-near}; N=${3:-600}; shift 3; CH=100
for l in $L; do for p in $P; do for f in $(seq 0 $CH $((N-1))); do while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-10}" ]; do sleep 0.1; done
	timeout 300 "$G" --headless --path "${AT:-.}" -s tests/odds.gd -- level=$l part=$p n=$CH from=$f "$@" > "$O/$l.$p.$f" 2>&1 & done; done; done; wait
cat "$O"/* | grep -E "SCRIPT|Parse|at: .*res:" | sort | uniq -c | head -8
cat "$O"/* | grep "^ODDS" | awk '{k=$2" "$3" "$4; if(!(k in n)) o[++m]=k; g[k]+=$5; on[k]+=$6; n[k]+=$7; } END{for(i=1;i<=m;i++){k=o[i]; split(k,q," "); if(q[1]" "!=last){printf "\n"; last=q[1]" "} printf "%-7s %-6s %5.1f m: %5.2f%% in   (%d of %d, %d on net)\n", q[1],q[2],q[3],100*g[k]/n[k],g[k],n[k],on[k]}}'
rm -r "$O"
