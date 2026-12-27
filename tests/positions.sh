#!/bin/bash
# tests/positions.sh [skill] [first seed] [last seed] [way.line.slot_out=0 ...]   Whole computer games, ten at once, added up. Compare at least twenty: 24 take about four minutes.
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
seq "${2:-1}" "${3:-8}" | xargs -P "${JOBS:-10}" -I{} timeout 200 "$G" --headless --path . -s tests/positions.gd -- seed={} skill="${1:-medium}" "${@:4}" 2>&1 | grep -E "^POS|SCRIPT ERROR|Parse Error" | python -c '
import sys, json
T = {}; g = 0
for l in sys.stdin:
    if not l.startswith("POS "): print(l.strip()); continue
    g += 1
    for k, v in json.loads(l[4:]).items(): T[k] = T.get(k, 0) + v
if not g: sys.exit("no games")
d = lambda a, b, f=1: f * T[a] / (T[b] or 1)
print("%d games: goals %.2f  shots %.1f  offsides %.1f  icings %.1f  penalties %.1f  stamina %.2f" % (g, T["goals"]/g, T["shots"]/g, T["offside"]/g, T["icing"]/g, T["pen"]/g, d("stamina", "stamina_n")))
print("red line: carried toward it %.0f a game, kept in %.0f%%, out %.0f a game, somebody within 2 m %.0f%%" % (T["tries"]/g, d("kept", "tries", 100), T["exits"]/g, d("met", "exits", 100)))
print("stepped up %.1f a game: got it back in there %.0f%%, went out %.0f%%; goals against within 12 s %.2f a game.  Joined the attack %.1f a game, %.0f%% of the time in there" % (T["ups"]/g, d("up_won", "ups", 100), d("up_out", "ups", 100), T["up_goal"]/g, T["joins"]/g, d("join_t", "in_t", 100)))
print("ball in deep: defence %.1f m past the red line, the deeper one %.1f" % (d("d_x", "att_t"), d("d_deepest", "att_t")))
print("coming at us over the blue line: %.0f a game, attackers %.2f, back %.2f (forwards %.2f), nobody back %.1f a game" % (T["rush"]/g, d("rush_att", "rush"), d("rush_back", "rush"), d("rush_f", "rush"), T["alone"]/g))
print("forwards the ball went past: flat out or getting there %.0f%%, %.1f m/s; back 3 s after losing it %.2f of 5" % (d("beat_sprint", "beat_t", 100), d("beat_speed", "beat_t"), d("back3", "lost")))'
