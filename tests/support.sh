#!/bin/bash
# tests/support.sh [medium|easy|hard = who you play] [first seed] [last seed] [mins=2 = shorter games] [way.zone.pinch=9 ...]   Whole games, ten at once, added up. Under twenty is mostly luck.
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
seq "${2:-1}" "${3:-20}" | xargs -P "${JOBS:-10}" -I{} timeout "${LIMIT:-200}" "$G" --headless --path "${AT:-.}" -s "${S:-tests/support.gd}" -- seed={} foe="${1:-medium}" "${@:4}" 2>&1 | grep -E "^SUP|SCRIPT ERROR|Parse Error" | python -c '
import sys, json
T = {}; g = 0
for l in sys.stdin:
    if not l.startswith("SUP "): print(l.strip()); continue
    g += 1
    for k, v in json.loads(l[4:]).items(): T[k] = T.get(k, 0) + v
if not g: sys.exit("no games")
d = lambda a, b, f=1: f * T[a] / (T[b] or 1)
print("%d games: goals %.2f - %.2f, shots %.1f - %.1f, offsides %.1f, penalties %.1f, hits %.1f" % (g, T["for"]/g, T["against"]/g, T["s_for"]/g, T["s_against"]/g, T["offside"]/g, T["pen"]/g, T["hits"]/g))
print("ball in deep: defence at %.1f and %.1f m, one in the picture %.0f%% of the time, one in the picture and open %.0f%%" % (d("d_x","t"), d("far_x","t"), d("seen","t",100), d("open","t",100)))
print("lost it in there %.1f a game: nearest teammate gets to %.1f m, second %.1f m after 1 s, forwards moving at them %.1f m/s, a poke or a hit %.0f%%, won back in there %.0f%%, out %.0f%%, goal against within 12 s %.2f a game" % (T["lost"]/g, d("near","lost"), d("near2","no_one"), d("toward","no_one"), d("went","lost",100), d("won","lost",100), d("out","lost",100), T["ga_after"]/g))
print("coming at us %.0f a game, nobody back %.1f a game" % (T["rush"]/g, T["alone"]/g))'
