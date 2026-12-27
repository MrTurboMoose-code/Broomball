"""An old small-town rink: wooden arches, a tin roof, painted boards on the walls, bleachers on one side only and wire round the ends. Read by arena.py."""
import random; rnd = random.Random(8)
WX, WY, EAVE, APEX = 42.0, 22.0, 5.5, 14.4; TALL = 1.2; BRIGHT = .86
rz = lambda y: EAVE + (APEX - EAVE) * math.sqrt(max(1 - (y / WY) ** 2, 0))
HALL = ["ofloor", "planks", "wains", "tin", "arch", "purlin", "barn", "obanner", "oflag", "olddark", "ocanteen"]; UNLIT = {"daylight", "glow"}
TONE_MORE = {"ofloor": (.27, .27, .26), "planks": (.62, .59, .50), "wains": (.10, .20, .15), "tin": (.46, .46, .45), "arch": (.40, .25, .13), "purlin": (.36, .25, .15), "barn": (.30, .11, .08), "obanner": (.3, .3, .3), "oflag": (.6, .3, .3), "olddark": (.03, .03, .03), "ocanteen": (.4, .2, .1),
    "bleach": (.35, .28, .19), "oseat": (.12, .25, .18), "orail": (.30, .28, .24), "post": (.42, .43, .44), "oslush": (.8, .82, .85), "tractor": (.42, .05, .04), "rubber": (.03, .03, .03), "drum": (.10, .16, .26), "daylight": (.8, .9, 1), "glow": (1, .3, .1), "fence": (.3, .3, .3)}
# floor
a = outline(.12); vs = [(x, y, 0) for x, y in a]; n = len(a); out = []
for x, y in a: k = min(WX / max(abs(x), 1e-6), WY / max(abs(y), 1e-6)); out.append((x * k, y * k, 0))
add("ofloor", vs + out, [(n + i, n + (i + 1) % n, (i + 1) % n, i) for i in range(n)])
for sx in (1, -1):
    for sy in (1, -1): add("ofloor", [(sx * WX, sy * WY * .4, -.004), (sx * WX, sy * WY, -.004), (sx * WX * .4, sy * WY, -.004), (sx * 22, sy * 13.5, -.004)], [(0, 1, 2, 3) if sx * sy > 0 else (3, 2, 1, 0)])
# bleachers, on the side of the penalty boxes only: rows must match OLD_* in view/arena.gd
ROWS, DEEP, RISE = 4, 1.25, .45
for r in range(ROWS):
    y0 = 14.9 + r * DEEP; z = .30 + r * RISE
    for a, b in ((-21, -1), (1, 21)):
        for k in range(3): box("bleach", a, b, y0 + k * .19, y0 + k * .19 + .17, z - .05, z)                     # planks to stand on, with gaps
        for k in range(2): box("oseat", a, b, y0 + .72 + k * .17, y0 + .87 + k * .17, z + .40, z + .44)
        for k in range(9): x = a + .4 + k * (b - a - .8) / 8; box("arch", x - .05, x + .05, y0 + .70, y0 + 1.06, z - .05, z + .40); box("arch", x - .05, x + .05, y0, y0 + .09, 0, z - .05)
for x in (-21, -1, 1, 21):
    beam("arch", (x, 14.9, .1), (x, 14.9 + ROWS * DEEP, .1 + ROWS * RISE), .06, .24); pipe("orail", [(x, 14.9, 0), (x, 14.9, 1.15), (x, 14.9 + ROWS * DEEP, 1.15 + ROWS * RISE)], .024)
# a rail and a bench along the other side, where people lean
for a, b in ((-28, -15.5), (15.5, 28)):
    for zz in (.55, 1.0): beam("orail", (a, -17.6, zz), (b, -17.6, zz), .04, .10)
    for k in range(6): x = a + k * (b - a) / 5; beam("orail", (x, -17.6, 0), (x, -17.6, 1.05), .08, .08)
for a, b in ((-13, -3), (3, 13)):
    box("oseat", a, b, -21.3, -21.7, .44, .49)
    for k in range(5): x = a + .3 + k * (b - a - .6) / 4; box("arch", x - .04, x + .04, -21.35, -21.65, 0, .44)
# walls, following the roof at the ends
wins = [(-9.5, -7.5, 5.8, 7.0), (-4.5, -2.5, 6.4, 7.6), (2.5, 4.5, 6.4, 7.6), (7.5, 9.5, 5.8, 7.0)]
def flatwall(m, s, a, b, z0, z1a, z1b, off=0.0):
    p = [(s * (WX - off), a, z0), (s * (WX - off), b, z0), (s * (WX - off), b, z1b), (s * (WX - off), a, z1a)]; add(m, p, [(3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)])
ys = sorted({-WY + i * WY / 22 for i in range(45)} | {v for w_ in wins for v in w_[:2]} | {-3.2, 3.2, 14.0, 15.1, -15.1, -14.0})
for s in (1, -1):
    for a, b in zip(ys, ys[1:]):
        flatwall("wains", s, a, b, 0, 1.2, 1.2); lo, hi = 1.2, None
        for w_ in wins:
            if w_[0] <= a and w_[1] >= b: flatwall("planks", s, a, b, 1.2, w_[2], w_[2]); flatwall("daylight", s, a, b, w_[2], w_[3], w_[3], -.12); lo = w_[3]
        flatwall("planks", s, a, b, lo, rz(a), rz(b))
    for a, b, l, h in wins:
        for y in (a, (a + b) / 2, b): box("arch", s * (WX - .06), s * (WX + .12), y - .04, y + .04, l, h)
        for z in (l, h): box("arch", s * (WX - .06), s * (WX + .12), a - .06, b + .06, z - .05, z + .05)
    for k in range(5): y = -16.5 + k * 8.25; box("arch", s * (WX - .22), s * WX, y - .12, y + .12, 0, rz(y) - .1)
    y0 = s * WY; add("wains", [(-WX, y0, 0), (WX, y0, 0), (WX, y0, 1.2), (-WX, y0, 1.2)], [(0, 1, 2, 3) if s > 0 else (3, 2, 1, 0)]); add("planks", [(-WX, y0, 1.2), (WX, y0, 1.2), (WX, y0, EAVE), (-WX, y0, EAVE)], [(0, 1, 2, 3) if s > 0 else (3, 2, 1, 0)])
box("barn", -WX + .02, -WX + .12, -3.2, 3.2, 0, 3.9); beam("olddark", (-WX + .1, -3.6, 4.0), (-WX + .1, 6.2, 4.0), .06, .08)           # the big sliding door, with a cross on it
for a, b in (((-3.1, .1), (3.1, 3.8)), ((3.1, .1), (-3.1, 3.8))): beam("arch", (-WX + .15, a[0], a[1]), (-WX + .15, b[0], b[1]), .05, .18)
for s in (1, -1): box("barn", s * (WX - .08), s * (WX - .02), 14.0, 15.1, 0, 2.1)
box("ocanteen", 0, 0, 0, 0, 0, 0) if False else None
# the hatch of the canteen
for y in (-15.1, -10.9): box("arch", WX - .5, WX - .02, y - .06, y + .06, 0, 2.5)
box("bleach", WX - .75, WX - .02, -15.2, -10.8, 1.0, 1.08); box("wains", WX - .5, WX - .45, -15.1, -10.9, 0, 1.0); box("olddark", WX - .06, WX - .03, -15.0, -11.0, 1.08, 2.4)
# the roof: tin on wooden arches
N = 28; cs = [WY * math.sin(math.pi * (i / N - .5)) for i in range(N + 1)]
for a, b in zip(cs, cs[1:]): add("tin", [(-WX, a, rz(a)), (WX, a, rz(a)), (WX, b, rz(b)), (-WX, b, rz(b))], [(3, 2, 1, 0)])
for k in range(13):
    x = -WX + .4 + k * (2 * WX - .8) / 12
    for a, b in zip(cs, cs[1:]): beam("arch", (x, a * .985, rz(a) - .36), (x, b * .985, rz(b) - .36), .20, .52)
    for s in (1, -1): box("arch", x - .14, x + .14, s * (WY - .5), s * WY, 0, EAVE)
for i in range(2, N - 1): y = cs[i]; beam("purlin", (-WX, y, rz(y) - .07), (WX, y, rz(y) - .07), .07, .14)
for k in range(0, 12, 3):                                                                                                               # iron rods across, like the old ones have
    x = -WX + .4 + k * (2 * WX - .8) / 12; z = 10.9; w_ = WY * math.sqrt(1 - ((z - EAVE) / (APEX - EAVE)) ** 2); pipe("olddark", [(x, -w_, z), (x, w_, z)], .02, 5); pipe("olddark", [(x, 0, z), (x, 0, APEX - .5)], .014, 5)
# dish lamps on pipes. A few have been dead for years
DEAD = {4, 13, 23}; lamps = []
for i, (x, y) in enumerate([(-34 + k * 8.5, y) for k in range(9) for y in (-9.5, 0, 9.5)]):
    z = rz(y) - 2.2; n = 14; ring_ = lambda r, zz: [(x + math.cos(math.tau * j / n) * r, y + math.sin(math.tau * j / n) * r, zz) for j in range(n)]
    add("lamp_case", ring_(.42, z) + ring_(.12, z + .30), [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)] + [((j + 1) % n, j, n + j, n + (j + 1) % n) for j in range(n)]); pipe("olddark", [(x, y, z + .28), (x, y, rz(y) - .2)], .015, 5)
    add("olddark" if i in DEAD else "lamp", ring_(.33, z + .05), [tuple(reversed(range(n)))])
    if i not in DEAD: lamps.append((x, y, z))
# heaters over the bleachers, one of them broken
for k in range(4): x = -16.5 + k * 11; box("lamp_case", x - 1.5, x + 1.5, 16.5, 16.9, 5.0, 5.12); box("olddark" if k == 1 else "glow", x - 1.4, x + 1.4, 16.55, 16.85, 4.98, 5.0); [pipe("olddark", [(x + d, 16.7, 5.1), (x + d, 16.7, rz(16.7) - .2)], .008, 4) for d in (-1.3, 1.3)]
# banners from better days, the flag, one scoreboard
def hang(m, x, y0, y1, z0, z1, s, k, n): parts.setdefault(m, []).append(([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], [(3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)], (y0, y1, z0, z1, s, k, n)))
for i, y in enumerate((-12.6, 11.8, 14.2)): hang("obanner", WX - .28, y - .8, y + .8, 3.6, 6.0, 1, i, 12); hang("obanner", -WX + .28, y - .8, y + .8, 3.6, 6.0, -1, i + 3, 12)
hang("oflag", -WX + .28, -2.0, 2.0, 8.6, 10.6, -1, 0, 1); hang("oflag", WX - .28, -1.7, 1.7, 10.6, 12.3, 1, 0, 1)
hang("ocanteen", WX - .52, -15.1, -10.9, 2.45, 3.1, 1, 0, 1)
box("arch", WX - .42, WX - .05, -3.0, 3.0, 7.9, 10.3); hang("score", WX - .43, -2.8, 2.8, 8.05, 10.15, 1, 0, 1)
for s in (1, -1): pipe("post", [(s * 30.35, 0, 1.1), (s * 30.35, 0, 3.35)], .035)
# what stands about: an old tractor that floods the ice, a pile of scraped snow, shovels, drums, spare nets, a pop machine
def wheel(x, y, r, w): pipe("rubber", [(x, y - w / 2, r), (x, y + w / 2, r)], r, 18); pipe("lamp_case", [(x, y - w / 2 - .01, r), (x, y + w / 2 + .01, r)], r * .5, 12)
x, y = -38.4, 8.0
box("tractor", x - .1, x + 1.7, y - .33, y + .33, .75, 1.35); box("tractor", x - .9, x - .1, y - .75, y - .5, .9, 1.35); box("tractor", x - .9, x - .1, y + .5, y + .75, .9, 1.35); box("olddark", x - .7, x - .2, y - .25, y + .25, 1.0, 1.1); box("olddark", x - .78, x - .7, y - .25, y + .25, 1.1, 1.5)
pipe("olddark", [(x + .9, y, 1.35), (x + .9, y, 2.1)], .04, 8); beam("olddark", (x + .1, y, 1.3), (x - .1, y, 1.65), .04, .04); pipe("drum", [(x - 2.4, y, 1.05), (x - 1.1, y, 1.05)], .55, 18); box("olddark", x - 2.5, x - 1.0, y - .6, y + .6, .42, .5)
for d in (-.62, .62): wheel(x - .5, y + d, .62, .3); wheel(x + 1.3, y + d * .75, .34, .16); wheel(x - 1.8, y + d, .3, .16)
def heap(m, cx, cy, r, h, seed):
    q = random.Random(seed); vs = [(cx, cy, h)]; fs = []
    for i in range(1, 6):
        for j in range(18): a = math.tau * j / 18; rr = r * i / 5 * q.uniform(.9, 1.1); vs.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr, max(h * (1 - (i / 5) ** 1.6) + (q.uniform(-.1, .1) * h if i < 5 else 0), -.02)))
    fs += [(0, 1 + j, 1 + (j + 1) % 18) for j in range(18)] + [(1 + (i - 1) * 18 + j, 1 + i * 18 + j, 1 + i * 18 + (j + 1) % 18, 1 + (i - 1) * 18 + (j + 1) % 18) for i in range(1, 5) for j in range(18)]
    add(m, vs, fs)
heap("oslush", -37.6, -6.4, 2.2, .95, 3); heap("oslush", -39.6, -8.2, 1.5, .6, 4)
for k in range(4): beam("bleach", (-WX + .5, -10.6 - k * .4, .1), (-WX + .1, -10.5 - k * .4, 1.6), .035, .035); box("olddark", -WX + .4, -WX + .62, -10.85 - k * .4, -10.4 - k * .4, .02, .4)
for x, y in ((38.8, 17.6), (39.7, 17.9), (39.2, 18.6), (-31.0, 19.8)): pipe("drum", [(x, y, 0), (x, y, .88)], .29, 16); add("drum", [(x + math.cos(math.tau * j / 16) * .29, y + math.sin(math.tau * j / 16) * .29, .88) for j in range(16)], [tuple(range(16))])
box("goal_red", WX - .95, WX - .1, -9.2, -8.24, 0, 1.95); box("lit", WX - .97, WX - .95, -9.1, -8.5, .7, 1.8)
for k in range(5): box("oseat", 36.5, 37.0, 19.9, 20.4, .42 + k * .11, .46 + k * .11)
LIT = (("lamp", (1, .93, .80), 30.0), ("daylight", (.72, .86, 1), 2.4), ("glow", (1, .28, .06), 6.0), ("score", (.1, .1, .12), 1))
def light_it():
    for x, y, z in lamps: area((x, y, z + .03), .7, .7, (430 if y else 520) * rnd.uniform(.75, 1.1), rnd.choice(((1, .95, .84), (1, .92, .78), (.95, 1, .90))))
    for s in (1, -1):
        for a, b, l, h in wins: area((s * (WX + .05), (a + b) / 2, (l + h) / 2), h - l, b - a, 90, (.72, .86, 1), (0, s * math.pi / 2, 0))
    for k in (0, 2, 3): area((-16.5 + k * 11, 16.7, 4.95), 2.8, .3, 45, (1, .35, .10))
