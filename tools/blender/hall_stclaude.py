"""St. Claude, after photos of the real one (research/LOCAL_TEAMS.md): big brown arches that come right down to the ground on both sides, old roof boards, rows of dish lamps,
a white block with windows to watch from at one end, a flag and a giant hockey stick hanging there, sponsors' signs and a scoreboard at the other. Read by arena.py."""
import random; rnd = random.Random(8)
WX, WY, EAVE, APEX = 40.0, 20.0, 1.4, 13.9; TALL = 1.2; BRIGHT = .86
rz = lambda y: EAVE + (APEX - EAVE) * max(1 - min(abs(y) / WY, 1) ** 1.75, 0) ** .66 + 1.5 * (1 - min(abs(y) / WY, 1))
HALL = ["ofloor", "deck", "arch", "purlin", "gplank", "gtin", "white", "oflag", "stick", "room", "olddark"]; UNLIT = {"glow"}
TONE_MORE = {"ofloor": (.24, .23, .22), "deck": (.62, .57, .49), "arch": (.22, .14, .09), "purlin": (.34, .25, .17), "gplank": (.34, .24, .16), "gtin": (.50, .50, .48), "white": (.80, .80, .77), "oflag": (.6, .3, .3), "stick": (.70, .64, .52), "room": (.72, .68, .60), "olddark": (.03, .03, .03),
    "bleach": (.35, .28, .19), "orail": (.62, .62, .60), "post": (.42, .43, .44), "glow": (1, .8, .5), "rubber": (.03, .03, .03)}
def quad(m, p, look, uv=None):              # a flat piece that faces `look`
    a, b, c = (Vector(p[k]) for k in (0, 1, 2)); f = (0, 1, 2, 3) if (b - a).cross(c - b).dot(Vector(look) - a) > 0 else (3, 2, 1, 0)
    parts.setdefault(m, []).append((p, [f]) + ((uv,) if uv else ()))
# floor
a = outline(.12); vs = [(x, y, 0) for x, y in a]; n = len(a); out = []
for x, y in a: k = min(WX / max(abs(x), 1e-6), WY / max(abs(y), 1e-6)); out.append((x * k, y * k, 0))
add("ofloor", vs + out, [(n + i, n + (i + 1) % n, (i + 1) % n, i) for i in range(n)])
for sx in (1, -1):
    for sy in (1, -1): add("ofloor", [(sx * WX, sy * WY * .4, -.004), (sx * WX, sy * WY, -.004), (sx * WX * .4, sy * WY, -.004), (sx * 22, sy * 13.5, -.004)], [(0, 1, 2, 3) if sx * sy > 0 else (3, 2, 1, 0)])
# the roof: boards on purlins on arches, all the way down
N = 36; cs = [WY * math.sin(math.pi * (i / N - .5)) for i in range(N + 1)]
for a, b in zip(cs, cs[1:]): quad("deck", [(-WX, a, rz(a)), (WX, a, rz(a)), (WX, b, rz(b)), (-WX, b, rz(b))], (0, 0, 2))
for s in (1, -1): quad("deck", [(-WX, s * WY, 0), (WX, s * WY, 0), (WX, s * WY, EAVE), (-WX, s * WY, EAVE)], (0, 0, 1))
for k in range(12):
    x = -WX + .4 + k * (2 * WX - .8) / 11
    for a, b in zip(cs, cs[1:]): beam("arch", (x, a * .975, max(rz(a) - .42, .2)), (x, b * .975, max(rz(b) - .42, .2)), .26, .74)
    for s in (1, -1): box("arch", x - .2, x + .2, s * (WY - 1.0), s * (WY - .1), 0, EAVE + .4)
for i in range(1, N): y = cs[i]; beam("purlin", (-WX, y, rz(y) - .12), (WX, y, rz(y) - .12), .07, .24)
for k in range(11):                                                  # crosswise sticks between them, two to a bay
    for d in (.33, .67):
        x = -WX + .4 + (k + d) * (2 * WX - .8) / 11
        for i in range(3, N - 3, 1): a, b = cs[i], cs[i + 1]; pipe("olddark", [(x, a, rz(a) - (.05 if i % 2 else .24)), (x, b, rz(b) - (.24 if i % 2 else .05))], .014, 4)
# a low fence behind the walkways, and somewhere to sit beside the ice
for s in (1, -1):
    for a, b in ((-34, -16), (16, 34)):
        for zz in (.5, 1.0): beam("orail", (a, s * 17.3, zz), (b, s * 17.3, zz), .04, .08)
        for k in range(8): x = a + k * (b - a) / 7; beam("orail", (x, s * 17.3, 0), (x, s * 17.3, 1.05), .07, .07)
    for a, b in ((-27, -16.5), (16.5, 27)):
        box("bleach", a, b, s * 15.35, s * 15.75, .42, .47)
        for k in range(6): x = a + .3 + k * (b - a - .6) / 5; box("arch", x - .04, x + .04, s * 15.4, s * 15.7, 0, .42)
for a, b in ((-12, -6.6), (6.6, 12)):
    box("bleach", a, b, 15.35, 15.75, .42, .47)
    for k in range(4): x = a + .3 + k * (b - a - .6) / 3; box("arch", x - .04, x + .04, 15.4, 15.7, 0, .42)
# the timekeeper's little white house, behind the penalty boxes
box("white", -1.35, 1.35, 14.1, 15.9, 0, .95); box("white", -1.35, 1.35, 15.8, 15.9, .95, 2.35); box("white", -1.55, 1.55, 13.95, 16.05, 2.35, 2.45)
for x in (-1.3, 0, 1.3): box("white", x - .05, x + .05, 14.1, 14.2, .95, 2.35)
for s in (1, -1): box("white", s * 1.25, s * 1.35, 14.1, 15.9, .95, 2.35)
add("white", [(-1.6, 13.9, 2.45), (1.6, 13.9, 2.45), (1.6, 15, 2.95), (-1.6, 15, 2.95), (1.6, 16.1, 2.45), (-1.6, 16.1, 2.45)], [(0, 1, 2, 3), (3, 2, 4, 5), (1, 4, 2), (5, 0, 3)])
# --- x = -: the white block with two rows of windows. People watch from in there (view/arena.gd: same numbers)
BX, BW, BT = -33.6, 11.0, 5.4
low = [(-8.6 + k * 2.9, -6.2 + k * 2.9, 1.0, 2.35) for k in range(6)]; high = [(-6.6 + k * 2.7, -4.3 + k * 2.7, 3.35, 4.75) for k in range(5)]
yy = sorted({-BW, BW} | {v for w_ in low + high for v in w_[:2]}); zz = [0, 1.0, 2.35, 3.35, 4.75, BT]
for a, b in zip(yy, yy[1:]):
    for l, h in zip(zz, zz[1:]):
        if not any(w_[0] <= a + 1e-6 and w_[1] >= b - 1e-6 and w_[2] <= l + 1e-6 and w_[3] >= h - 1e-6 for w_ in low + high): quad("white", [(BX, a, l), (BX, b, l), (BX, b, h), (BX, a, h)], (0, 0, 1))
for z0, z1 in ((0, 2.8), (2.85, BT)):                                # the rooms behind
    quad("room", [(BX - 3.6, -BW, z0), (BX - 3.6, BW, z0), (BX - 3.6, BW, z1), (BX - 3.6, -BW, z1)], (BX, 0, z0 + 1)); quad("room", [(BX - 3.6, -BW, z0 + .02), (BX, -BW, z0 + .02), (BX, BW, z0 + .02), (BX - 3.6, BW, z0 + .02)], (BX - 1, 0, z0 + 1)); quad("room", [(BX - 3.6, -BW, z1), (BX, -BW, z1), (BX, BW, z1), (BX - 3.6, BW, z1)], (BX - 1, 0, z0 + 1))
    for y in (-6, 0, 6): box("glow", BX - 2.0, BX - 1.8, y - .8, y + .8, z1 - .08, z1 - .03)
for a, b, l, h in low + high:
    for y in (a, b): box("orail", BX - .06, BX + .05, y - .05, y + .05, l, h)
    for z in (l, h): box("orail", BX - .06, BX + .05, a, b, z - .05, z + .05)
quad("white", [(BX - .02, -BW, BT), (BX - .02, BW, BT), (-WX, BW, BT), (-WX, -BW, BT)], (BX, 0, 9))
for s in (1, -1): quad("white", [(BX, s * BW, 0), (-WX, s * BW, 0), (-WX, s * BW, BT), (BX, s * BW, BT)], (BX, s * 15, 1))
box("white", BX, BX + 1.7, 8.2, 11.0, 3.0, 3.12)                      # the small balcony beside the windows
for y in (8.2, 9.13, 10.07, 11.0): beam("orail", (BX + 1.65, y, 3.12), (BX + 1.65, y, 4.1), .05, .05)
for z in (3.6, 4.1): beam("orail", (BX + 1.65, 8.2, z), (BX + 1.65, 11.0, z), .05, .06)
# the gables, up to the arches: boards at that end, tin at the other
ys = [-WY + i * WY / 24 for i in range(49)]
for a, b in zip(ys, ys[1:]):
    quad("gplank", [(-WX + .02, a, 0), (-WX + .02, b, 0), (-WX + .02, b, rz(b)), (-WX + .02, a, rz(a))], (0, 0, 1)); quad("gtin", [(WX - .02, a, 0), (WX - .02, b, 0), (WX - .02, b, rz(b)), (WX - .02, a, rz(a))], (0, 0, 1))
for s in (1, -1):
    for y in (-10, -3.4, 3.4, 10): box("arch", s * (WX - .2), s * WX, y - .12, y + .12, 0, rz(y) - .2)
# the stick with the arena's name, and the flag under it
SX, UP = 0.0, 3.2                                     # up under the ridge, over the game's camera
box("stick", SX - .05, SX + .05, -4.2, 4.2, 10.0 + UP, 10.02 + UP)
for s in (1, -1): quad("stick", [(SX + s * .05, -4.2, 9.72 + UP), (SX + s * .05, 4.2, 9.72 + UP), (SX + s * .05, 4.2, 10.0 + UP), (SX + s * .05, -4.2, 10.0 + UP)], (s * 99, 0, 9.8 + UP), (-4.2, 4.2, 9.72 + UP, 10.0 + UP, -s, 0, 1))
beam("white", (SX, 4.1, 9.86 + UP), (SX, 5.7, 10.30 + UP), .10, .34); beam("olddark", (SX, 5.2, 10.16 + UP), (SX, 5.75, 10.32 + UP), .115, .36); beam("olddark", (SX, -4.7, 9.86 + UP), (SX, -4.2, 9.86 + UP), .12, .30)
for y in (-3.4, 0, 3.4): pipe("olddark", [(SX, y, 10.0 + UP), (SX, y, rz(y) - .3)], .012, 4)
for s in (1, -1): quad("oflag", [(SX + s * .02, -1.1, 8.3 + UP), (SX + s * .02, 1.1, 8.3 + UP), (SX + s * .02, 1.1, 9.6 + UP), (SX + s * .02, -1.1, 9.6 + UP)], (s * 99, 0, 9 + UP), (-1.1, 1.1, 8.3 + UP, 9.6 + UP, -s, 0, 1))
# --- x = +: tall white boards behind the net, signs on a white wall and the scoreboard over the door
for a, b in ((-9.5, -1.7), (1.7, 9.5)): box("white", 31.0, 31.12, a, b, 0, 2.5)
box("white", 31.0, 31.12, -1.7, 1.7, 2.1, 2.5); box("olddark", 31.4, 31.45, -1.7, 1.7, 0, 2.1)
box("white", 35.8, 36.0, -10.4, 10.4, 0, 6.4)
for k in range(6): WALL_ADS.append((k * 2 + 1, (35.78, (-6.6 if k < 3 else 6.6), 3.25 + (k % 3) * 1.12), (0, -1, 0), (-1, 0, 0), 1.35))
def hang(m, x, y0, y1, z0, z1, s, k, n): parts.setdefault(m, []).append(([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], [(3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)], (y0, y1, z0, z1, s, k, n)))
box("olddark", 35.55, 35.8, -2.4, 2.4, 4.3, 6.2); hang("score", 35.54, -2.3, 2.3, 4.4, 6.1, 1, 0, 1)
box("goal_red", WX - 5.6, WX - 4.9, -13.0, -12.1, 0, 1.95); box("rubber", 34.0, 35.4, 11.2, 13.4, 0, .9)
# dish lamps, five rows
lamps = []
for i, (x, y) in enumerate([(-32 + k * 8.0, y) for k in range(9) for y in (-11.5, -6, 0, 6, 11.5)]):
    z = rz(y) - 1.35; n = 14; ring_ = lambda r, zz: [(x + math.cos(math.tau * j / n) * r, y + math.sin(math.tau * j / n) * r, zz) for j in range(n)]
    add("lamp_case", ring_(.42, z) + ring_(.12, z + .30), [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)] + [((j + 1) % n, j, n + j, n + (j + 1) % n) for j in range(n)]); pipe("olddark", [(x, y, z + .28), (x, y, rz(y) - .2)], .015, 5)
    add("lamp", ring_(.33, z + .05), [tuple(reversed(range(n)))]); lamps.append((x, y, z))
LIT = (("lamp", (1, .95, .86), 30.0), ("glow", (1, .82, .55), 5.0), ("score", (.1, .1, .12), 1))
def light_it():
    for x, y, z in lamps: area((x, y, z + .03), .7, .7, 300 * rnd.uniform(.85, 1.1), rnd.choice(((1, .95, .86), (1, .93, .82), (.97, 1, .94))))
    for z in (2.6, 5.2):
        for y in (-6, 0, 6): area((BX - 1.9, y, z), .3, 1.6, 60, (1, .84, .62))
