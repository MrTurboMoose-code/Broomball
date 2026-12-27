#!/bin/bash
# Several copies in one online game over a bad connection. Usage: tests/crowd.sh [people] [window]     window = the host and the first two in a window, with pictures in shots/
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
P=${1:-5}; PORT=$((24850 + P)); O=$(mktemp -d); pids=()
for n in $(seq 0 $((P - 1))); do
  [ "$2" = window ] && [ $n -gt 0 ] && sleep 3          # windows open slowly: they have to come in one after the other
  W=--headless; [ "$2" = window ] && [ $n -lt 3 ] && W="--windowed --resolution 1280x720"
  timeout 150 "$G" $W --path . -s tests/crowd.gd -- --no-settings --no-helper --port=$PORT to=127.0.0.1:$PORT --lag=60 --loss=2 people=$P n=$n > "$O/$n" 2>&1 & pids+=($!)
done
bad=0; for p in "${pids[@]}"; do wait $p || bad=1; done
cat "$O"/* | grep -E "FAIL|CROWD|ERROR|gd:|late, sending|metres|jumping" ; grep -q "SCRIPT ERROR" "$O"/* && bad=1; [ -n "$KEEP" ] && cp "$O"/* "$KEEP"/; rm -r "$O"; exit $bad
