"""How often an attacker is right in front of the net (within 3 m of it) while the ball is in that end, by how long it's been in there. Six computer games at once, about a minute.
python tools/video/front.py [skill]      Before R48: 21% in all, 27% from two seconds on. After: 35% and 48%."""
import sys, os, json, math, subprocess
from concurrent.futures import ThreadPoolExecutor
SKILL = sys.argv[1] if len(sys.argv) > 1 else "medium"
GODOT = os.environ.get("GODOT") or os.path.expandvars(r"%LOCALAPPDATA%/Godot/4.8/Godot_v4.8-stable_win64_console.exe")
def game(seed):
    r = subprocess.run([GODOT, "--headless", "--path", ".", "-s", "res://tests/film_like.gd", "--", f"seed={seed}", f"skill={SKILL}"], capture_output=True, text=True, encoding="utf-8", errors="ignore")
    return [json.loads(l[3:]) for l in r.stdout.splitlines() if l.startswith("FL ")]
with ThreadPoolExecutor(6) as ex: games = list(ex.map(game, range(1, 7)))
seen = {}
for g in games:
    since, side = None, 0
    for f in g:
        x = f["b"][0]; end = 1 if x > 0 else -1
        if not f["live"] or abs(x) < 9: since = None; continue
        if since is None or end != side: since, side = f["t"], end
        if abs(x) < 12: continue
        team = [t for t in (0, 1) if f["att"][t] == end][0]
        near = min(math.dist(p[1:3], (26 * end, 0)) for p in f["p"] if p[0] == team and not p[4])
        c = seen.setdefault(min(int(f["t"] - since) // 2 * 2, 6), [0, 0]); c[0] += 1; c[1] += near < 3
def share(low): c = [v for k, v in seen.items() if k >= low]; return 100 * sum(v[1] for v in c) / sum(v[0] for v in c)
for k, c in sorted(seen.items()): print(f"{k} s on: {100 * c[1] / c[0]:.0f}%")
print(f"in all {share(0):.0f}%, from two seconds on {share(2):.0f}%")
