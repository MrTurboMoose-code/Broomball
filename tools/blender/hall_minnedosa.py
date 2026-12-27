"""Minnedosa's new arena, after the builder's photos (research/LOCAL_TEAMS.md): all white, wavy white panels under the roof, blue seats up on one side behind a black rail, signs on the wall
opposite, two rows of windows across one end and the scoreboard at the other. Read by arena.py."""
WX, WY, EAVE, APEX = 40.0, 26.0, 9.4, 14.2; TALL = 1.2; BRIGHT = 1.0; YB = 17.5                       # YB: the wall with the signs. The seats are on the other side, out to -WY
rz = lambda y: 14.2 - .0072 * (y + 2) ** 2
HALL = ["mfloor", "mroof", "mwall", "mblock", "mbaffle", "mline", "mdeck", "mwords", "room", "olddark"]; UNLIT = {"glow"}
TONE_MORE = {"mfloor": (.42, .42, .42), "mroof": (.80, .81, .81), "mwall": (.84, .85, .86), "mblock": (.86, .87, .88), "mbaffle": (.88, .88, .88), "mline": (.04, .04, .045), "mdeck": (.33, .33, .34), "mwords": (.6, .6, .6), "room": (.45, .45, .46), "olddark": (.03, .03, .03),
    "mseat": (.03, .09, .42), "mrail": (.03, .03, .035), "mblue": (.03, .10, .45), "mred": (.55, .04, .05), "glow": (1, 1, 1)}
def quad(m, p, look, uv=None):              # a flat piece that faces `look`
    a, b, c = (Vector(p[k]) for k in (0, 1, 2)); f = (0, 1, 2, 3) if (b - a).cross(c - b).dot(Vector(look) - a) > 0 else (3, 2, 1, 0)
    parts.setdefault(m, []).append((p, [f]) + ((uv,) if uv else ()))
def wall(m, x, y0, y1, z0, look):            # one piece from z0 up to the roof: in strips the light got dark seams
    ys = [y0 + (y1 - y0) * i / 16 for i in range(17)]; p = [(x, y0, z0), (x, y1, z0)] + [(x, y, rz(y)) for y in reversed(ys)]; f = tuple(range(len(p)))
    parts.setdefault(m, []).append((p, [f if look > x else tuple(reversed(f))]))
# floor
a = outline(.12); vs = [(x, y, 0) for x, y in a]; n = len(a); out = []
for x, y in a: k = min(WX / max(abs(x), 1e-6), WY / max(abs(y), 1e-6)); out.append((x * k, y * k, 0))
add("mfloor", vs + out, [(n + i, n + (i + 1) % n, (i + 1) % n, i) for i in range(n)])
for sx in (1, -1):
    for sy in (1, -1): add("mfloor", [(sx * WX, sy * WY * .4, -.004), (sx * WX, sy * WY, -.004), (sx * WX * .4, sy * WY, -.004), (sx * 22, sy * 13.5, -.004)], [(0, 1, 2, 3) if sx * sy > 0 else (3, 2, 1, 0)])
# the roof, black pipes along it, and the wavy panels hanging across
N = 14; cs = [-WY + i * (WY + YB) / N for i in range(N + 1)]
for a, b in zip(cs, cs[1:]): quad("mroof", [(-WX, a, rz(a)), (WX, a, rz(a)), (WX, b, rz(b)), (-WX, b, rz(b))], (0, 0, 2))
for y in (-14.5, -10, -5, 0, 5, 10, 14.5): pipe("mline", [(-WX, y, rz(y) - .16), (WX, y, rz(y) - .16)], .045, 5)
for k in range(15):
    x = -35 + k * 5.0; pts = [(-12.6 + j * .7, rz(-12.6 + j * .7) - .75 - .17 * math.sin(j * .7 * 1.45 + k * .9)) for j in range(41)]
    for (a, za), (b, zb) in zip(pts, pts[1:]):
        for s in (1, -1): quad("mbaffle", [(x + s * .02, a, za - .27), (x + s * .02, b, zb - .27), (x + s * .02, b, zb + .27), (x + s * .02, a, za + .27)], (x + s * 9, a, za))
        quad("mbaffle", [(x - .02, a, za - .27), (x + .02, a, za - .27), (x + .02, b, zb - .27), (x - .02, b, zb - .27)], (x, a, 0))
# the wall with the signs
quad("mwall", [(-WX, YB, 0), (WX, YB, 0), (WX, YB, rz(YB)), (-WX, YB, rz(YB))], (0, 0, 2))
for k in range(12): WALL_ADS.append((k * 5 + 2, (-8.6 + (k % 4) * 5.7, YB - .03, 4.3 + (k // 4) * 1.15), (1, 0, 0), (0, -1, 0), 1.0))
for x in (-24.0, 22.0): box("mblock", x - 1.8, x + 1.8, YB - .08, YB, 0, 3.6)
# the side with the seats: a white wall with doors in it, then three rows of blue up on top (view/arena.gd: same numbers)
SY, SZ = -16.6, 3.6
doors = [(-23.5, -20.5), (-9.2, -6.4), (6.4, 9.2), (20.5, 23.5)]; xs = sorted({-WX, WX} | {v for d_ in doors for v in d_})
for a, b in zip(xs, xs[1:]):
    hole = any(d_[0] <= a and d_[1] >= b for d_ in doors)
    quad("mblock", [(a, SY, 2.3 if hole else 0), (b, SY, 2.3 if hole else 0), (b, SY, SZ + .35), (a, SY, SZ + .35)], (0, 0, 2))
    if hole:
        quad("room", [(a, SY - 1.6, 0), (b, SY - 1.6, 0), (b, SY - 1.6, 2.3), (a, SY - 1.6, 2.3)], (0, 0, 1)); quad("room", [(a, SY - 1.6, 2.3), (b, SY - 1.6, 2.3), (b, SY, 2.3), (a, SY, 2.3)], (a, SY - 1, 0))
        for x in (a, b): quad("room", [(x, SY - 1.6, 0), (x, SY, 0), (x, SY, 2.3), (x, SY - 1.6, 2.3)], ((a + b) / 2, SY - 1, 1))
        box("mred", b + .05, b + .25, SY + .01, SY + .06, 0, 2.3)
for x, k in ((-4.6, 1), (4.6, 2)): parts.setdefault("mwords", []).append(([(x - .9, SY + .02, 2.55), (x + .9, SY + .02, 2.55), (x + .9, SY + .02, 2.78), (x - .9, SY + .02, 2.78)], [(1, 0, 3, 2)], ("words", x - .9, x + .9, 2.55, 2.78, k, -1)))
ROWS, DEEP, RISE = 3, 1.15, .42
for r in range(ROWS):
    y0 = SY - .5 - r * DEEP; z = SZ + r * RISE; quad("mdeck", [(-WX, y0, z), (WX, y0, z), (WX, y0 - DEEP, z), (-WX, y0 - DEEP, z)], (0, y0, z + 1)); quad("mdeck", [(-WX, y0, z - RISE), (WX, y0, z - RISE), (WX, y0, z), (-WX, y0, z)], (0, 0, z))
    for a, b in ((-29, -18.4), (-17, -6.4), (-5, 5), (6.4, 17), (18.4, 29)):
        for k in range(int((b - a) / .56)):
            x = a + k * .56; box("mseat", x + .04, x + .50, y0 - .55, y0 - .95, z + .40, z + .46); add("mseat", *(lambda p: (p, [(0, 1, 2, 3), (3, 2, 1, 0)]))([(x + .04, y0 - .93, z + .44), (x + .50, y0 - .93, z + .44), (x + .48, y0 - 1.05, z + .90), (x + .06, y0 - 1.05, z + .90)]))
        for x in (a + .1, b - .1): beam("mrail", (x, y0 - .75, z), (x, y0 - .75, z + .42), .05, .05)
y1 = SY - .5 - ROWS * DEEP; z1 = SZ + (ROWS - 1) * RISE; quad("mdeck", [(-WX, y1, z1 + .01), (WX, y1, z1 + .01), (WX, -WY, z1 + .01), (-WX, -WY, z1 + .01)], (0, y1, 99)); quad("mdeck", [(-WX, SY, SZ + .35), (WX, SY, SZ + .35), (WX, SY - .5, SZ + .35), (-WX, SY - .5, SZ + .35)], (0, SY, 99))
box("mblock", -WX, WX, y1 - .1, y1 - .2, z1, z1 + .95)               # the walking track is behind this
quad("mwall", [(-WX, -WY, z1), (WX, -WY, z1), (WX, -WY, rz(-WY)), (-WX, -WY, rz(-WY))], (0, 0, 5))
beam("mrail", (-WX, SY - .2, SZ + 1.35), (WX, SY - .2, SZ + 1.35), .07, .09)
for k in range(41): x = -WX + k * 2.0; beam("mrail", (x, SY - .2, SZ + .35), (x, SY - .2, SZ + 1.35), .06, .06)
for k in range(10): x = -36 + k * 8; box("glow", x - 1.2, x + 1.2, -20.6, -20.45, rz(-20.5) - .5, rz(-20.5) - .42); box("lamp_case", x - 1.25, x + 1.25, -20.65, -20.4, rz(-20.5) - .42, rz(-20.5) - .34)
# --- x = +: two rows of windows. x = -: the scoreboard
BX = 34.0; cols = [(-14.4 + k * 3.2, -11.6 + k * 3.2) for k in range(9)]; rows_ = [(1.15, 2.35), (3.35, 5.75)]; ends = [SY] + [v for c_ in cols for v in c_] + [YB]
wall("mblock", BX, SY, YB, 5.75, 0)
for l, h in ((0, 1.15), (2.35, 3.35)): quad("mblock", [(BX, SY, l), (BX, YB, l), (BX, YB, h), (BX, SY, h)], (0, 0, 1))
for l, h in rows_:
    for a, b in zip(ends[::2], ends[1::2]): box("mblock", BX, BX + .12, a, b, l, h)
for z0, z2 in ((0, 2.9), (2.95, 6.2)):
    quad("room", [(BX + 4, SY, z0), (BX + 4, YB, z0), (BX + 4, YB, z2), (BX + 4, SY, z2)], (0, 0, 1)); quad("room", [(BX, SY, z0 + .02), (BX + 4, SY, z0 + .02), (BX + 4, YB, z0 + .02), (BX, YB, z0 + .02)], (BX + 1, 0, z0 + 1)); quad("room", [(BX, SY, z2), (BX + 4, SY, z2), (BX + 4, YB, z2), (BX, YB, z2)], (BX + 1, 0, z0 + 1))
    for y in (-10, -3, 4, 11): box("glow", BX + 1.9, BX + 2.05, y - 1.1, y + 1.1, z2 - .08, z2 - .03)
for a, b in cols:
    for l, h in rows_:
        for y in (a, (a + b) / 2, b): box("mrail", BX - .05, BX + .05, y - .04, y + .04, l, h)
        for z in (l, h): box("mrail", BX - .05, BX + .05, a, b, z - .04, z + .04)
wall("mwall", -WX, -WY, YB, 0, 0)
quad("mwall", [(WX, -WY, 0), (WX, SY, 0), (WX, SY, rz(SY)), (WX, -WY, rz(-WY))], (0, 0, 2))
def hang(m, x, y0, y1, z0, z1, s, k, n): parts.setdefault(m, []).append(([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], [(3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)], (y0, y1, z0, z1, s, k, n)))
SX = -WX + .5; box("olddark", -WX, SX - .01, -3.1, 3.1, 5.6, 8.65); hang("score", SX, -3.0, 3.0, 5.7, 7.95, -1, 0, 1)
parts.setdefault("mwords", []).append(([(SX, -3.0, 7.95), (SX, 3.0, 7.95), (SX, 3.0, 8.6), (SX, -3.0, 8.6)], [(0, 1, 2, 3)], ("words", -3.0, 3.0, 7.95, 8.6, 0, 1)))
for y in (-7.4, 7.4): WALL_ADS.append((3 if y < 0 else 8, (-WX + .05, y, 7.2), (0, 1, 0), (1, 0, 0), 1.1))
box("goal_red", -38.5, -37.6, 13.6, 14.4, 0, 1.95); box("mblock", -39.9, -39.8, -13.5, -10.5, 0, 3.4)
# speakers over centre ice
for x, y in ((-.9, 0), (.9, 0), (0, -.9), (0, .9)): box("olddark", x - .22, x + .22, y - .22, y + .22, 12.3, 13.4)
# round lamps
lamps = []
for x, y in [(-31 + k * 8.4, y) for k in range(8) for y in (-10.5, -3.5, 3.5, 10.5)]:
    z = rz(y) - 1.35; n = 14; ring_ = lambda r, zz: [(x + math.cos(math.tau * j / n) * r, y + math.sin(math.tau * j / n) * r, zz) for j in range(n)]
    add("lamp_case", ring_(.30, z) + ring_(.22, z + .16), [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)] + [((j + 1) % n, j, n + j, n + (j + 1) % n) for j in range(n)]); pipe("olddark", [(x, y, z + .14), (x, y, rz(y) - .1)], .015, 5)
    add("lamp", ring_(.27, z + .03), [tuple(reversed(range(n)))]); lamps.append((x, y, z))
LIT = (("lamp", (.98, .99, 1), 36.0), ("glow", (1, .98, .95), 14.0), ("score", (.1, .1, .12), 1))
def light_it():
    for x, y, z in lamps: area((x, y, z), .6, .6, 520, (.97, .985, 1))
    for k in range(10): area((-36 + k * 8, -20.52, rz(-20.5) - .52), 2.4, .15, 60, (1, .98, .95))
    for z in (2.7, 6.0):
        for y in (-10, -3, 4, 11): area((BX + 1.95, y, z), .2, 2.2, 130, (1, .97, .92))
