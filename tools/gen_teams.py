"""Makes the eight made-up teams and the local ones (real clubs, made-up people) in data/teams.json. Running it again undoes anything edited by hand. Run: python tools/gen_teams.py"""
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
shooters = {"steady": "steady", "launcher": "hard", "puller": "medium", "grounder": "steady", "wild": "wild"}      # the five there used to be: still drawn from, so everybody else about the people stays the same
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
DEFENCE = dict(THR="man", WHI="man", RCR="mixed", ELV="house", PEL="mixed", BUF="house", NOR="house", GOP="mixed")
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
        p["swing"] = random.choice(["drive", "drive", "golf"]); p["shooter"] = shooters[random.choice(list(shooters))]; ps.append(p)
    out.append(dict(name=full, short=short, shirt=c1, trim=c2, style=style, goalie=dict(name=name(), number=nums[10], shoots="L" if build.random() < .6 else "R", height=round(180 + build.gauss(0, 5)), weight=round(84 * shape(build))), players=ps))
# Every club also has a men's and a women's team. Whoever is on the mixed one plays for theirs too, in the same spot; the other spots get somebody new.
new = random.Random(36)
MEN = [n for n in first if n not in women and n != "Stacey"] + "Kevin Brent Luc Stefan Colton Evan Mitch Dustin Shane Rob Paul Marcel".split()
WOMEN = women + "Candace Krista Janelle Heather Michelle Colette Olivia Rachel Pam Lindsay Sheila Yvonne".split()
taken = {p["name"] for t in out for p in t["players"] + [t["goalie"]]}
def person(t, bias, k, g):
    here = t["men"] + t["women"]; mine = t["women" if g else "men"]
    while True:
        a, b = new.choice(WOMEN if g else MEN), new.choice(last); n = f"{a} {b}"
        if n not in taken and all(q is None or q["name"].split()[1] != b for q in here) and all(q is None or q["name"].split()[0] != a for q in mine): break
    taken.add(n); num = new.choice([x for x in range(2, 99) if all(q is None or q["number"] != x for q in here)])
    side = "L" if new.random() < .6 else "R"
    if k == 10: return dict(name=n, number=num, shoots=side, height=round((176 if g else 180) + new.gauss(0, 4)), weight=round((74 if g else 84) * shape(new)))
    job = ["C", "LW", "RW", "LD", "RD"][k % 5]; p = dict(name=n, number=num, job=job)
    extra = EXTRA[new.choice(["C", "LW", "RW"] if job in ("LD", "RD") else ["LD", "RD"]) if new.random() < .16 else job]
    for s in ("speed", "control", "shot", "aim", "defend", "check"):
        p[s] = round(min(5, max(1, (3.15 if k < 5 else 2.75) + bias.get(s, 0) + extra.get(s, 0) + new.uniform(-.7, .7))), 1)
    tall = {"LD": 3, "RD": 3, "C": 0}.get(job, -1) + (4 if t["short"] == "BUF" else 0)
    p["shoots"] = side; p["height"] = round((166 if g else 179) + tall + new.gauss(0, 5.5))
    p["weight"] = min(126, round((23.8 if g else 25.6) * (p["height"] / 100) ** 2 * shape(new, 1.5 if t["short"] == "BUF" else -1.2 if t["short"] == "WHI" else 0)))
    p["swing"] = new.choice(["drive", "drive", "golf"]); p["shooter"] = shooters[new.choice(list(shooters))]; return p
for t, (*_, bias) in zip(out, teams):
    all11 = t.pop("players") + [t.pop("goalie")]
    t["defence"] = DEFENCE[t["short"]]; t["mixed"] = "".join("F" if p["name"].split()[0] in women else "M" for p in all11)
    t["men"] = [p if x == "M" else None for p, x in zip(all11, t["mixed"])]; t["women"] = [p if x == "F" else None for p, x in zip(all11, t["mixed"])]
    for k in range(11):
        g = t["mixed"][k] == "M"; t["women" if g else "men"][k] = person(t, bias, k, g)
# Goalies are big and heavy, so they fill the net. Five of the sixteen are skinny instead: those are the quick ones who throw themselves about (playtest, R37)
size = random.Random(3737); skinny = set(size.sample(range(16), 5))
for k, t in enumerate(out):
    for j, x in enumerate(("men", "women")):
        p = t[x][10]; thin = k * 2 + j in skinny; g = x == "women"
        p["height"] = round((169 if g else 181) + size.gauss(0, 4)); p["weight"] = min(126, round((23.8 if g else 26.0) * (p["height"] / 100) ** 2 * (size.uniform(.76, .84) if thin else size.uniform(1.14, 1.40))))
# Real local clubs (playtest, R41). Only the name, colours and crest are theirs: everybody on them is made up, and they all play the same way, nothing is meant by it
LOCAL = [("St. Claude Stallions", "STC", "#cc2020", "#f4f4f2"), ("Odessa Bandits", "ODE", "#f0f0ee", "#131417"), ("Estevan Raiders", "EST", "#c4201f", "#24408e"), ("Bruno Axemen", "BRU", "#f0b41e", "#121214"),
 ("Tenby Stingers", "TEN", "#131316", "#f7cf12"), ("Norgate Storm", "NGT", "#f0641e", "#f4f4f2"), ("Riding Mountain Roughnecks", "RMR", "#f5ae0c", "#131316"), ("Haywood Nomads", "HAY", "#2a93a6", "#f4f4f2"),
 ("Gold Diggers", "GLD", "#f2bf1c", "#131316"), ("Dauphin Clippers", "CLP", "#121619", "#f2f2f0"), ("McCreary Missing Link", "MCC", "#efece2", "#2450a4"), ("Team Manitoba", "MAN", "#f3f3f1", "#f2a81c"), ("Glenella Jokers", "GLN", "#2344c4", "#d8262c")]
ONLY = {"GLD": "women"}      # a women's team, so that's the only one they have (playtest)
new = random.Random(41); odd2 = random.Random(4141)
for full, short, c1, c2 in LOCAL:
    t = dict(name=full, short=short, shirt=c1, trim=c2, style="all-round", local=True, defence="mixed", mixed="".join(odd2.sample("MMMMMFFFFF", 10)) + odd2.choice("MF"), men=[None] * 11, women=[None] * 11)
    if short in ONLY: t["only"] = ONLY[short]; t["mixed"] = "F" * 11
    for k in range(11):
        for g in (True,) if short in ONLY else (False, True):
            p = person(t, {}, k, g); p["name"] = p["name"].replace("Desrosiers", "Desjardins")      # the announcer has no recording of the first one
            t["women" if g else "men"][k] = p
            if k == 10: thin = odd2.random() < .3; p["height"] = round((169 if g else 181) + odd2.gauss(0, 4)); p["weight"] = min(126, round((23.8 if g else 26.0) * (p["height"] / 100) ** 2 * (odd2.uniform(.76, .84) if thin else odd2.uniform(1.14, 1.40))))
    out.append(t)
txt = '{\n  "_about": "The teams, each with a men\'s and a women\'s team. local: a real club, with made-up people. only: a club with just that one team. Ratings run 1 to 5 and 3 is average. The first five players are line 1, the next five line 2 (centre, two wings, two defence), and the last one is the goalie. mixed: who is on the mixed team, spot by spot: M = the one from the men\'s team, F = from the women\'s. swing: drive or golf. shooter: a name from shooters.json. shoots: L or R. height in cm, weight in kg. defence: how they defend, mixed, man (man on man) or house (a square in front of the net).",\n  "teams": [\n'
rows = []
for t in out:
    head = json.dumps({k: t[k] for k in ("name", "short", "defence", "shirt", "trim", "style", "mixed", "local", "only") if k in t}, ensure_ascii=False)[1:-1]
    rows.append("    {" + head + "".join(',\n    "%s": [\n' % x + ",\n".join("      " + json.dumps(p, ensure_ascii=False) for p in t[x]) + "\n    ]" for x in ("men", "women") if t[x][0]) + "}")
(D/"teams.json").write_text(txt + ",\n".join(rows) + "\n  ]\n}\n", encoding="utf-8", newline="\n")
