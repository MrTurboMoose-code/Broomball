"""A rink on a small lake, a bit like Minnedosa's in February: low plywood boards, no glass, more rinks beside it, fishing shacks, wooded hills all round.
Read by arena.py. The far shore is a picture made by lake_view.py."""
import random; rnd = random.Random(12)
WX, WY = 42.0, 24.0; TALL = .95; BRIGHT = 1.0
from lake_sky import *
HALL = ["rink2", "snowfar", "snow"]                                           # where the two meet, the far one lies on top
UNLIT = set()
TONE_MORE = {"snow": (.86, .88, .92), "snowfar": (.86, .88, .92), "rink2": (.70, .76, .82), "dam": (.4, .4, .4), "ply": (.52, .40, .26), "logs": (.33, .22, .13), "shack_a": (.45, .08, .06), "shack_b": (.08, .20, .36), "shack_c": (.12, .26, .16), "shack_d": (.62, .60, .55),
    "wool": (.5, .45, .3), "hay": (.62, .48, .22), "truck_a": (.42, .04, .04), "truck_b": (.80, .81, .82), "truck_c": (.06, .10, .20), "rubber": (.03, .03, .03), "pane": (.04, .06, .08), "post": (.34, .25, .16), "drum": (.20, .12, .08), "bulb": (.9, .8, .6), "pipe": (.35, .36, .38), "lflag": (.6, .3, .3), "fence": (.1, .1, .1), "tlight": (.5, .05, .03)}
def noise(x, y):
    v = 0; a = 1
    for k in range(4): f = .11 * 2.1 ** k; v += a * math.sin(x * f * 1.7 + 3.1 * k + 1.3 * math.sin(y * f * 1.3 + k)) * math.sin(y * f * 1.9 + 1.7 * k + 1.1 * math.sin(x * f * .9 + 2 * k)); a *= .5
    return v
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(min(max((x - a) / (b - a), 0), 1))
R2 = [(30.0, 37.5), (-30.0, 37.5), (30.0, -37.5), (-30.0, -37.5)]                    # the other rinks: their ice is the same picture, so their middles sit on its grid
def edge2(x, y, c, hx=26.0, hy=10.5, cr=7.0):
    qx, qy = abs(x - c[0]) - (hx - cr), abs(y - c[1]) - (hy - cr); return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - cr
def snow_h(x, y, g):                                                                   # shovelled up round every rink, trodden flat where people stand
    benches = y < 0 and abs(x) < 15; door = y > 0 and abs(x) < 7
    top = .85 + .22 * noise(x * 2.3, y * 2.3); a, b, c_, d = (3.2, 4.6, 5.4, 8.5) if benches or door else (1.9, 3.1, 3.9, 6.6)
    bank = top * ss(a, b, g) * (1 - ss(c_, d, g)); path = 1 - ss(20, 27, abs(x)) if False else 1
    if x > 30 and abs(y) < 2.2: bank *= .12                                          # the way in, from the parking
    h = .035 + bank * path + .05 * noise(x, y) * ss(4, 9, g) + .025 * noise(x * 5, y * 5) * ss(1.5, 3, g)
    for c in R2:
        e = edge2(x, y, c)
        if e < 5: h = -.03 if e < .15 else .02 + .55 * (1 + .3 * noise(x * 2, y * 2)) * ss(.5, 1.6, e) * (1 - ss(2.0, 4.0, e)) + .03 * noise(x, y)
    return max(h, -.03 if h < 0 else .012)
# the snow: round our rink by its outline, then a plain grid
GS = [.13, .5, 1.0, 1.5, 2.0, 2.4, 2.8, 3.2, 3.6, 4.0, 4.5, 5.0, 5.6, 6.3, 7.1, 8.0, 9.0]
rings = [outline(g, .7) for g in GS]; n = len(rings[0])
vs = [(x, y, .012 if i == 0 else snow_h(x, y, GS[i])) for i, rg in enumerate(rings) for x, y in rg]
add("snow", vs, [((i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n, i * n + j) for i in range(len(GS) - 1) for j in range(n)])
def far_grid():
    q = lambda lim, st: [-150 + 0 * st] and None
    xs = [-190, -150, -120, -100] + [-88 + k * 1.1 for k in range(161)] + [100, 120, 150, 190]; ys_ = [-190, -150, -120, -95, -78, -68] + [-60 + k * 1.1 for k in range(110)] + [68, 78, 95, 120, 150, 190]
    vs, at = [], {}; fs = []
    def e0(x, y): qx, qy = abs(x) - (HX - CR), abs(y) - (HY - CR); return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - CR
    for i, x in enumerate(xs):
        for j, y in enumerate(ys_):
            g = e0(x, y)
            if g > 7.4: at[i, j] = len(vs); vs.append((x, y, snow_h(x, y, g) + .012 * (1 - ss(8.6, 9.6, g))))
    for i in range(len(xs) - 1):
        for j in range(len(ys_) - 1):
            c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            if all(k in at for k in c) and not any(all(edge2(xs[p], ys_[q_], r_) < -.25 for p, q_ in c) for r_ in R2): fs.append(tuple(at[k] for k in c))
    add("snowfar", vs, fs)
far_grid()
def outline2(c, g, hx=26.0, hy=10.5, cr=7.0):
    out = []
    for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for s in range(9): a = math.pi / 2 * (q + s / 8); out.append((c[0] + sx * (hx - cr) + math.cos(a) * (cr + g), c[1] + sy * (hy - cr) + math.sin(a) * (cr + g)))
    return out
for c in R2:
    o = outline2(c, .05); add("rink2", [(x, y, .0) for x, y in o], [tuple(range(len(o)))])
    a, b = outline2(c, .1), outline2(c, .16); m = len(a); lo = .45
    add("ply", [(x, y, z) for ps, z in ((a, 0), (a, lo), (b, lo), (b, 0)) for x, y in ps], [(r * m + k, r * m + m + k, r * m + m + (k + 1) % m, r * m + (k + 1) % m) for r in range(3) for k in range(m)])
    for s in (1, -1):                                                                  # small nets, or two boots for posts
        gx = c[0] + s * 22.5
        pipe("goal_red", [(gx, c[1] - .9, 0), (gx, c[1] - .9, 1.2), (gx, c[1] + .9, 1.2), (gx, c[1] + .9, 0)], .035, 6); pipe("goal_red", [(gx, c[1] - .9, .04), (gx + s * .9, c[1] - .7, .04), (gx + s * .9, c[1] + .7, .04), (gx, c[1] + .9, .04)], .025, 6)
        for z in (.4, .8): pipe("alu", [(gx + s * (.9 - z * .6), c[1] - .8, z), (gx + s * (.9 - z * .6), c[1] + .8, z)], .008, 4)
        for k in range(7): y = c[1] - .75 + k * .25; pipe("alu", [(gx, y, 1.2), (gx + s * .9, y, .04)], .008, 4)
def ground(x, y): qx, qy = abs(x) - (HX - CR), abs(y) - (HY - CR); return snow_h(x, y, math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - CR)
def turned(m, fn, x, y, turn, z=0):                                                   # build something at the middle, then put it there
    global parts
    was, parts = parts, {}; fn(); mine, parts = parts, was; c, s = math.cos(turn), math.sin(turn)
    for k, l in mine.items():
        for v, f in l: add(k, [(x + p[0] * c - p[1] * s, y + p[0] * s + p[1] * c, z + p[2]) for p in v], f)
def prism(m, prof, y0, y1):                                                            # a side view (x, z), pulled out from y0 to y1
    n = len(prof); add(m, [(x, y, z) for y in (y0, y1) for x, z in prof], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(k, k + n, (k + 1) % n + n, (k + 1) % n) for k in range(n)])
def cabin(col, w, d, h, stove=True):
    def f():
        box(col, -w / 2, w / 2, -d / 2, d / 2, 0, h); prism("snow", [(-w / 2 - .22, h - .02), (0, h + w * .24), (w / 2 + .22, h - .02), (w / 2 + .22, h + .13), (0, h + w * .24 + .17), (-w / 2 - .22, h + .13)], -d / 2 - .2, d / 2 + .2)
        for s in (1, -1): add(col, [(-w / 2, s * d / 2, h), (w / 2, s * d / 2, h), (0, s * d / 2, h + w * .24)], [(0, 1, 2) if s < 0 else (2, 1, 0)])
        box("logs", -.42, .42, -d / 2 - .04, -d / 2, .05, min(h - .15, 1.95)); box("pane", w / 2, w / 2 + .03, -.35, .35, h * .45, h * .8); box("pane", -w / 2 - .03, -w / 2, -.35, .35, h * .45, h * .8)
        if stove: pipe("pane", [(w * .25, d * .2, h), (w * .25, d * .2, h + 1.1)], .07, 8); pipe("pane", [(w * .25, d * .2, h + 1.12), (w * .25, d * .2, h + 1.18)], .13, 8)
    return f
def truck(col):
    def f():
        prism(col, [(-2.65, .55), (2.6, .55), (2.65, .95), (2.45, 1.12), (1.25, 1.2), (.62, 1.72), (-.75, 1.74), (-.95, 1.15), (-2.65, 1.12)], -.93, .93); box("pane", -2.5, -1.05, -.78, .78, 1.10, 1.14)
        for s in (1, -1): prism("pane", [(1.02, 1.22), (.58, 1.64), (-.62, 1.66), (-.70, 1.22)], s * .935 - .004, s * .935 + .004); box("tlight", -2.67, -2.64, s * .72 - .1, s * .72 + .1, .78, 1.05); box("bulb", 2.62, 2.66, s * .68 - .16, s * .68 + .16, .78, .94)
        add("pane", [(1.26, -.78, 1.215), (1.26, .78, 1.215), (.65, .72, 1.70), (.65, -.72, 1.70)], [(0, 1, 2, 3)]); box("alu", 2.6, 2.74, -.9, .9, .48, .64); box("alu", -2.76, -2.63, -.9, .9, .48, .62)
        for x in (1.72, -1.7):
            for s in (1, -1): pipe("rubber", [(x, s * .70, .39), (x, s * .96, .39)], .39, 18); add("rubber", [(x + math.cos(math.tau * j / 18) * .39, s * .96, .39 + math.sin(math.tau * j / 18) * .39) for j in range(18)], [tuple(range(18)) if s < 0 else tuple(reversed(range(18)))]); pipe("alu", [(x, s * .9, .39), (x, s * .97, .39)], .20, 10); add("alu", [(x + math.cos(math.tau * j / 10) * .2, s * .97, .39 + math.sin(math.tau * j / 10) * .2) for j in range(10)], [tuple(range(10)) if s < 0 else tuple(reversed(range(10)))])
    return f
# parked on the ice past the end, the warm-up shack, the fishing shacks out on the lake
for k, (x, y, t, c) in enumerate(((43.5, -9.5, 2.9, "truck_a"), (46.0, 6.5, 3.35, "truck_b"), (44.4, 11.6, 3.0, "truck_c"), (52.5, -5.0, 1.4, "truck_b"), (-47.0, 15.8, .4, "truck_a"), (-78, -9, 2.2, "truck_c"))): turned("", truck(c), x, y, t, .04)
turned("", cabin("logs", 4.4, 6.0, 2.4), 41.5, -17.6, .9, .03)
for x, y, t, c, w in ((-58, -13, .3, "shack_a", 2.0), (-66, 4, 1.2, "shack_b", 2.2), (-73, -20, 2.0, "shack_d", 1.8), (-83, 12, .7, "shack_c", 2.1), (-61, 19, 2.6, "shack_d", 1.9), (73, -16, .5, "shack_b", 2.0), (82, 8, 1.6, "shack_a", 2.0), (69, 15, 2.2, "shack_c", 1.9)): turned("", cabin(c, w, w * 1.3, 1.9), x, y, t, .03)
# straw bales to sit on, a fire in a drum, shovels in the bank
def bale(x, y, t): turned("", lambda: box("hay", -.5, .5, -.23, .23, 0, .42), x, y, t, max(ground(x, y) - .03, 0))
for k in range(5): bale(18.4 + k * 1.35, 14.0 + .1 * (k % 2), .05 * (k - 2)); bale(-24 + k * 1.35, 14.05, .06 * (2 - k)); bale(18.0 + k * 1.4, -14.1, .04 * k); bale(-24.2 + k * 1.3, -14.0, -.05 * k)
for x, y in ((35.6, 4.2), (-34.6, -5.6), (38.0, -11.5)): pipe("drum", [(x, y, .02), (x, y, .92)], .29, 14); pipe("logs", [(x - .1, y, .7), (x + .12, y + .08, 1.12)], .05, 6); pipe("logs", [(x + .1, y - .1, .7), (x - .05, y + .05, 1.08)], .04, 6)
for x, y, t in ((26.5, 15.0, .3), (27.2, 14.6, -.2), (-27.4, 14.6, .2), (24.8, -16.0, -.3)): z = ground(x, y); beam("post", (x, y, z), (x + .3 * t, y + .15, z + 1.35), .035, .035); beam("shack_b", (x, y, z - .1), (x + .02, y, z + .28), .32, .03)
# poles with lamps for the evening, a string of bulbs, the flag
poles = [(-20, 16.6), (20, 16.6), (-20, -17.6), (20, -17.6)]
for x, y in poles: pipe("post", [(x, y, 0), (x, y, 7.4)], .10, 8); s = 1 if y > 0 else -1; beam("post", (x - .7, y, 7.1), (x + .7, y, 7.1), .09, .09); [box("pipe", x + d - .2, x + d + .2, y - s * .34, y - s * .1, 6.85, 7.15) for d in (-.5, .5)]
for a, b in ((poles[0], poles[1]), (poles[2], poles[3])):
    q = [(a[0] + (b[0] - a[0]) * i / 32, a[1], 6.7 - 1.5 * (1 - (i / 16 - 1) ** 2)) for i in range(33)]; pipe("pane", q, .012, 4)
    for p in q[1:-1]: pipe("bulb", [(p[0], p[1], p[2] - .13), (p[0], p[1], p[2] - .02)], .045, 6)
def hang(m, x, y0, y1, z0, z1, s, k, n): parts.setdefault(m, []).append(([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], [(3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)], (y0, y1, z0, z1, s, k, n)))
pipe("pipe", [(39.2, -3.2, 0), (39.2, -3.2, 8.2)], .045, 8); hang("lflag", 39.2, -3.15, -1.0, 6.9, 8.05, 1, 0, 1); hang("lflag", 39.21, -3.15, -1.0, 6.9, 8.05, -1, 0, 1)
for s in (1, -1): pipe("post", [(s * 30.35, 0, 0), (s * 30.35, 0, 3.35)], .05)
LIT = ()
def flat_uv(o):                                                                         # the light on the snow, from above: most of the picture for what is near, a strip of it for the other rinks
    l = o.data.uv_layers["UV2"].data; w_ = lambda t, c: t / (abs(t) + c) * (190 + c) / 190
    for p in o.data.polygons:
        mid = p.center; k = min(range(4), key=lambda i: math.dist(R2[i], mid[:2]))
        for li in p.loop_indices:
            v = o.data.vertices[o.data.loops[li].vertex_index].co
            l[li].uv = ((k + .02 + .96 * (v.x - R2[k][0] + 26.5) / 53) / 4, .83 + .16 * (v.y - R2[k][1] + 11) / 22) if o.name == "rink2" else (.5 + .498 * w_(v.x, 80), .40 + .398 * w_(v.y, 40))
def light_it():
    sky_nodes(sc.world, .62); sun_lamp(6.2)
    for k in ("snow", "snowfar"): smooth(objs[k])
    vs, fs = [], []; m = 90                                                             # plain hills, only for reflections and the light. The real ones are in the picture
    for k in range(m): a = math.tau * k / m; r = 300; h = 26 + 22 * abs(math.sin(a)) + 5 * math.sin(a * 7) + 3 * math.sin(a * 13 + 1); vs += [(math.cos(a) * r, math.sin(a) * r, -2), (math.cos(a) * r, math.sin(a) * r, h)]
    for k in range(m): j = (k + 1) % m; fs.append((k * 2, k * 2 + 1, j * 2 + 1, j * 2))
    me = bpy.data.meshes.new("hills"); me.from_pydata(vs, [], fs); mat(link(me, "hills"), "hills", (.26, .23, .22))
