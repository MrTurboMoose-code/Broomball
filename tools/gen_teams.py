"""Makes the eight made-up teams in data/teams.json. Running it again undoes anything edited by hand. Run: python tools/gen_teams.py"""
import json, random
from pathlib import Path
D = Path(__file__).resolve().parent.parent / "data"
random.seed(1909)
first = "Dale Kelsey Murray Jodi Wade Tara Curtis Brenda Riley Shauna Garth Carla Trent Amy Lyle Kim Derek Jill Brody Nicole Kurt Dana Scott Leanne Travis Robyn Darcy Erin Cody Tanya Neil Holly Blair Megan Grant Stacey Ross Corinne Ty Angela".split()
last = "Hrycak Penner Dueck Friesen Kowalchuk Boychuk Lafreniere Reimer Sawatzky McTavish Olafson Bilodeau Wiens Fehr Danyluk Chartrand Toews Klassen Gauthier Melnyk Sigurdson Hiebert Desrosiers Funk Stefansson Marchand Braun Zacharias Kehler Lagimodiere Ostrowski Bergen Unrau Thiessen Pruden Rempel Harder Loewen Dyck Carriere Guenther Peters Martens Neufeld Hnatiuk Cole Baker Nault Yaremko Epp".split()
teams = [("Grain Belt Threshers", "THR", "#d9a400", "#3a2a10", "hits hard", dict(check=1, speed=-.3)), ("Whitemud Blizzard", "WHI", "#7fc4ff", "#0f2d55", "fast", dict(speed=1, check=-.5)),
 ("Red Coulee Rattlers", "RCR", "#c3282d", "#22191a", "shoots a lot", dict(shot=1, defend=-.5)), ("Elevator City Ironworks", "ELV", "#6d7886", "#1b2027", "stays at home", dict(defend=1, shot=-.5)),
 ("Pelican Narrows Paddlers", "PEL", "#1a9c8b", "#08332f", "moves the ball", dict(aim=1, check=-.5)), ("Buffalo Pound Stampede", "BUF", "#7a4a26", "#f0dfc0", "big and slow", dict(check=1.3, shot=.5, speed=-.4)),
 ("Northern Lights", "NOR", "#6b3fc4", "#aef25b", "tricky", dict(control=1, defend=-.5)), ("Gravel Road Gophers", "GOP", "#4d8f3a", "#f4f1e6", "never quits", dict(speed=.4, control=.3))]
shooters = {k: v for k, v in json.loads((D/"shooters.json").read_text(encoding="utf-8")).items() if not k.startswith("_")}
names = [f"{a} {b}" for a in first for b in last]; random.shuffle(names)
used, out = set(), []
# defence usually swings harder, forwards are usually faster with better hands. About one in six is built the other way
odd = random.Random(77)
EXTRA = {"C": dict(control=.7, speed=.3, aim=.2, shot=-.2), "LW": dict(speed=.8, control=.4, shot=-.2, check=-.2), "RW": dict(speed=.6, control=.4, aim=.3, check=-.2),
 "LD": dict(defend=.6, check=.4, shot=.7, speed=-.5, control=-.4), "RD": dict(defend=.5, check=.3, shot=.9, speed=-.5, control=-.4)}
def shape(rng, lean=0):       # slim, average, solid or heavy, as a share of the usual weight for their height
    return rng.choices([rng.uniform(.78, .88), rng.uniform(.92, 1.06), rng.uniform(1.12, 1.24), rng.uniform(1.30, 1.48)], [3 - lean, 4, 3 + lean, 1.4 + lean])[0]
build = random.Random(7)     # height (cm), weight (kg) and which side they shoot from
women = json.loads((D/"looks.json").read_text(encoding="utf-8"))["women"]
def name():
    while True:
        n = names.pop()
        if n.split()[1] not in used or len(used) >= len(last): used.add(n.split()[1]); return n
for full, short, c1, c2, style, bias in teams:
    used.clear(); nums = random.sample(range(2, 99), 11); ps = []
    for k in range(10):
        job = ["C", "LW", "RW", "LD", "RD"][k % 5]; base = 3.15 if k < 5 else 2.75
        extra = EXTRA[odd.choice(["C", "LW", "RW"] if job in ("LD", "RD") else ["LD", "RD"]) if odd.random() < .16 else job]
        p = dict(name=name(), number=nums[k], job=job)
        for s in ("speed", "control", "shot", "aim", "defend", "check"):
            p[s] = round(min(5, max(1, base + bias.get(s, 0) + extra.get(s, 0) + random.uniform(-.7, .7))), 1)
        g = p["name"].split()[0] in women; tall = {"LD": 3, "RD": 3, "C": 0}.get(job, -1) + (4 if short == "BUF" else 0)
        p["shoots"] = "L" if build.random() < .6 else "R"; p["height"] = round((166 if g else 179) + tall + build.gauss(0, 5.5))
        p["weight"] = round((23.8 if g else 25.6) * (p["height"] / 100) ** 2 * shape(build, 1.5 if short == "BUF" else -1.2 if short == "WHI" else 0))
        p["weight"] = min(p["weight"], 126)
        p["swing"] = random.choice(["drive", "drive", "golf"]); p["shooter"] = random.choice(list(shooters)); ps.append(p)
    out.append(dict(name=full, short=short, shirt=c1, trim=c2, style=style, goalie=dict(name=name(), number=nums[10], shoots="L" if build.random() < .6 else "R", height=round(180 + build.gauss(0, 5)), weight=round(84 * shape(build))), players=ps))
txt = '{\n  "_about": "The made-up teams. Ratings run 1 to 5 and 3 is average. The first five players are line 1, the next five line 2 (centre, two wings, two defence). swing: drive or golf. shooter: a name from shooters.json. shoots: L or R. height in cm, weight in kg.",\n  "teams": [\n'
rows = []
for t in out:
    ps = ",\n".join("      " + json.dumps(p, ensure_ascii=False) for p in t["players"])
    head = json.dumps({k: v for k, v in t.items() if k != "players"}, ensure_ascii=False)[1:-1]
    rows.append("    {" + head + ', "players": [\n' + ps + "\n    ]}")
(D/"teams.json").write_text(txt + ",\n".join(rows) + "\n  ]\n}\n", encoding="utf-8", newline="\n")
