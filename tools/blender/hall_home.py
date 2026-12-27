"""The big arena: stands all the way round, block walls, a steel roof. Read by arena.py, which has the boards, benches and light."""
# --- floor and rubber mats
def ring_floor():
    a = outline(.12); vs = [(x, y, 0) for x, y in a]; n = len(a); out = []
    for x, y in a:
        k = min(WX / max(abs(x), 1e-6), WY / max(abs(y), 1e-6)); out.append((x * k, y * k, 0))
    add("floor", vs + out, [(n + i, n + (i + 1) % n, (i + 1) % n, i) for i in range(n)])         # facing up: the other way round it isn't drawn at all
ring_floor(); 
for sx in (1, -1):
    for sy in (1, -1): add("floor", [(sx * WX, sy * WY * .4, -.004), (sx * WX, sy * WY, -.004), (sx * WX * .4, sy * WY, -.004), (sx * 22, sy * 13.5, -.004)], [(0, 1, 2, 3) if sx * sy > 0 else (3, 2, 1, 0)])
    # a yellow line to walk along, round the outside of the boards
def ring_line(m, g0, g1, z):
    a, b = outline(g0), outline(g1); n = len(a); add(m, [(x, y, z) for x, y in a + b], [(n + i, n + (i + 1) % n, (i + 1) % n, i) for i in range(n)])
ring_line("edge", 1.1, 1.2, .010)
# --- stands down both sides: seat positions must match view/arena.gd
ROWS, DEEP, RISE = 5, 1.4, .6
for s in (1, -1):
    for r in range(ROWS):
        y0 = 14.1 + r * DEEP; y1 = y0 + DEEP; z = .15 + r * RISE + .0
        box("concrete", -28, 28, s * y0, s * y1, 0 if r == 0 else z - RISE, z); box("edge", -28, 28, s * y0, s * (y0 + .05), z - .002, z + .004)
        for a, b in ((-27.6, -15.2), (-13.6, -.8), (.8, 13.6), (15.2, 27.6)):
            box("seat", a, b, s * (y0 + .72), s * (y0 + 1.04), z + .40, z + .45)
            for k in range(int((b - a) / 2.05) + 1): x = a + .15 + k * (b - a - .3) / int((b - a) / 2.05); box("steel_dark", x - .03, x + .03, s * (y0 + .78), s * (y0 + .98), z, z + .40)
    ya = s * 14.12
    for a, b in ((-28, -15.2), (-13.6, -.8), (.8, 13.6), (15.2, 28)):       # railing along the front
        for zz in (.7, 1.15): pipe("rail", [(a, ya, zz), (b, ya, zz)], .022)
        for k in range(int((b - a) / 1.8) + 1): x = a + k * (b - a) / int((b - a) / 1.8); pipe("rail", [(x, ya, .15), (x, ya, 1.15)], .02, 6)
    for xe in (-28, 28):                                                    # railing down the ends
        pipe("rail", [(xe, ya, 1.15), (xe, s * (14.1 + ROWS * DEEP), 1.15 + (ROWS - 1) * RISE + .3)], .022)
        for r in range(ROWS + 1): y = 14.1 + min(r * DEEP, ROWS * DEEP - .05); pipe("rail", [(xe, s * y, 0), (xe, s * y, 1.15 + r * RISE * .94)], .02, 6)
    yb = 14.1 + ROWS * DEEP; box("concrete", -28, 28, s * yb, s * (yb + .1), 0, .15 + (ROWS - 1) * RISE)
    for zz in (.55, 1.0): pipe("rail", [(-28, s * yb, 2.55 + zz), (28, s * yb, 2.55 + zz)], .022)
    for k in range(17): pipe("rail", [(-28 + k * 3.5, s * yb, 2.5), (-28 + k * 3.5, s * yb, 3.55)], .02, 6)
# low stands behind each net
for s in (1, -1):
    for r in range(3):
        x0 = 32.4 + r * 1.3; z = .15 + r * .5; box("concrete", s * x0, s * (x0 + 1.3), -9, 9, 0 if r == 0 else z - .5, z)
        for a, b in ((-8.7, -.7), (.7, 8.7)):
            box("seat", s * (x0 + .66), s * (x0 + .98), a, b, z + .40, z + .45)
            for k in range(5): y = a + .15 + k * (b - a - .3) / 4; box("steel_dark", s * (x0 + .72), s * (x0 + .92), y - .03, y + .03, z, z + .4)
# curved stands in the four corners, so there's a crowd all the way round: must match view/arena.gd
CROWS, CR0, CA0, CA1 = 4, 12.0, math.radians(29), math.radians(53)
def arc(m, sx, sy, r0, r1, a0, a1, z0, z1, n=10):
    vs = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1)): vs.append((sx * (HX - CR + math.cos(a) * r), sy * (HY - CR + math.sin(a) * r), z))
    fs = [(0, 1, 2, 3), (n * 4 + 3, n * 4 + 2, n * 4 + 1, n * 4)]
    for i in range(n):
        for k in range(4): fs.append((i * 4 + k, i * 4 + 4 + k, i * 4 + 4 + (k + 1) % 4, i * 4 + (k + 1) % 4))
    add(m, vs, fs if sx * sy > 0 else [tuple(reversed(f)) for f in fs])
def on_arc(sx, sy, r, a, z): return (sx * (HX - CR + math.cos(a) * r), sy * (HY - CR + math.sin(a) * r), z)
for sx in (1, -1):
    for sy in (1, -1):
        for r in range(CROWS):
            r0 = CR0 + r * DEEP; z = .15 + r * RISE
            arc("concrete", sx, sy, r0, r0 + DEEP, CA0, CA1, 0 if r == 0 else z - RISE, z); arc("edge", sx, sy, r0, r0 + .05, CA0, CA1, z - .002, z + .004)
            pad = .35 / r0; arc("seat", sx, sy, r0 + .72, r0 + 1.04, CA0 + pad, CA1 - pad, z + .40, z + .45)
            for k in range(4):
                a = CA0 + pad * 1.5 + (CA1 - CA0 - pad * 3) * k / 3; arc("steel_dark", sx, sy, r0 + .78, r0 + .98, a - .03 / r0, a + .03 / r0, z, z + .40, 1)
        for zz in (.7, 1.15): pipe("rail", [on_arc(sx, sy, CR0 + .02, CA0 + (CA1 - CA0) * i / 12, zz) for i in range(13)], .022)
        for i in range(5): a = CA0 + (CA1 - CA0) * i / 4; pipe("rail", [on_arc(sx, sy, CR0 + .02, a, .15), on_arc(sx, sy, CR0 + .02, a, 1.15)], .02, 6)
        rb = CR0 + CROWS * DEEP; top = .15 + (CROWS - 1) * RISE
        arc("concrete", sx, sy, rb, rb + .1, CA0, CA1, 0, top)
        for zz in (.55, 1.0): pipe("rail", [on_arc(sx, sy, rb, CA0 + (CA1 - CA0) * i / 12, top + zz) for i in range(13)], .022)
        for i in range(6): a = CA0 + (CA1 - CA0) * i / 5; pipe("rail", [on_arc(sx, sy, rb, a, top), on_arc(sx, sy, rb, a, top + 1.0)], .02, 6)
        for a in (CA0, CA1):
            pipe("rail", [on_arc(sx, sy, CR0 + .02, a, 1.15), on_arc(sx, sy, rb, a, top + 1.0)], .022)
            for r in range(1, CROWS): pipe("rail", [on_arc(sx, sy, CR0 + r * DEEP, a, 0), on_arc(sx, sy, CR0 + r * DEEP, a, 1.15 + r * RISE * .94)], .02, 6)
        # bins by the way in
        for a in (math.radians(25.5), math.radians(57)):
            x, y, _ = on_arc(sx, sy, CR0 + 1.0, a, 0); pipe("steel_dark", [(x, y, 0), (x, y, .82)], .27, 14); pipe("cap", [(x, y, .82), (x, y, .90)], .29, 14)
# --- what stands about in a rink: the ice machine by its door, drinks machines, tables, stacked mats and spare nets
def machine(x, y):
    box("alu", x - 1.9, x + 1.5, y - 1.0, y + 1.0, .45, 1.15); box("cap", x - 1.9, x + .3, y - 1.0, y + 1.0, 1.15, 2.1); box("board", x - 1.95, x + .35, y - 1.02, y + 1.02, 1.42, 1.62)
    box("dark", x + .55, x + 1.2, y - .4, y + .4, 1.15, 1.75); pipe("frame", [(x + 1.3, y, 1.15), (x + 1.45, y, 1.75)], .03); box("dark", x + 1.5, x + 2.1, y - 1.15, y + 1.15, .08, .55)
    for wx in (x - 1.3, x + .9):
        for s in (1, -1): pipe("dark", [(wx, y + s * .72, .42), (wx, y + s * 1.05, .42)], .42, 18)
machine(-38.6, -2.0)
for y, m in ((15.4, "cap"), (16.6, "goal_red"), (-16.0, "cap")): box(m, WX - .95, WX - .1, y - .48, y + .48, 0, 1.95); box("lit", WX - .97, WX - .95, y - .38, y + .22, .7, 1.8)
for x, y in ((-40.6, 13.0), (-40.6, 14.9), (40.3, -10.8), (40.3, -13.0)):
    box("wood", x - .4, x + .4, y - .8, y + .8, .72, .77)
    for s in (1, -1): pipe("steel_dark", [(x, y + s * .6, 0), (x, y + s * .6, .72)], .03, 6)
for k in range(7): box("cap" if k % 2 else "mat", -41.6, -40.0, -19.4, -17.0, k * .13, k * .13 + .12)
for s in (1, -1):                                             # chairs stacked by the wall
    for k in range(6): box("seat", -39.6 + (1 if s < 0 else 78.3) , -39.1 + (1 if s < 0 else 78.3), s * 20.6, s * 21.1, .42 + k * .11, .46 + k * .11)
# --- walls: painted block with a blue band; the +x end has the lobby windows and the canteen, the -x end the ice machine's door
def wall(ax, s, holes=()):
    L = WY if ax == "x" else WX; cuts = sorted({-L, L, *[h[0] for h in holes], *[h[1] for h in holes]})
    def quad(m, a, b, z0, z1, off=0.0):
        W = (WX if ax == "x" else WY) - off
        if ax == "x": p = [(s * W, a, z0), (s * W, b, z0), (s * W, b, z1), (s * W, a, z1)]; f = (3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)
        else: p = [(a, s * W, z0), (b, s * W, z0), (b, s * W, z1), (a, s * W, z1)]; f = (0, 1, 2, 3) if s > 0 else (3, 2, 1, 0)
        add(m, p, [f])
    for a, b in zip(cuts, cuts[1:]):
        hs = [h for h in holes if h[0] <= a and h[1] >= b]; z = 0
        for lo_, hi_ in sorted((h[2], h[3]) for h in hs) + [(EAVE, EAVE)]:
            for m, l, h in (("block_blue", 0, 1.3), ("band", 1.3, 1.5), ("block", 1.5, EAVE)):
                l2, h2 = max(z, l), min(lo_, h)
                if h2 > l2: quad(m, a, b, l2, h2)
            z = hi_
    return quad
wins = [(-15 + k * 3.4, -15 + k * 3.4 + 3.0, 1.0, 3.3) for k in range(6)] + [(8.4, 13.4, 1.1, 2.7)]
qe = wall("x", 1, wins); qw = wall("x", -1, [(-4.5, .5, 0, 3.6), (8, 9.2, 0, 2.2), (-14, -12.8, 0, 2.2)]); wall("y", 1); wall("y", -1)
for a, b, l, h in wins:
    qe("lobby", a, b, l, h, -.35)
    for y in (a, b): box("frame", WX - .06, WX + .35, y - .05, y + .05, l, h)
    box("frame", WX - .08, WX + .35, a - .05, b + .05, l - .08, l); box("frame", WX - .06, WX + .35, a - .05, b + .05, h, h + .08)
    if b - a < 4: box("frame", WX - .04, WX + .03, (a + b) / 2 - .03, (a + b) / 2 + .03, l, h)
box("wood", WX - .55, WX + .1, 8.3, 13.5, 1.02, 1.1); pass
for a, b, h in ((-4.5, .5, 3.6), (8, 9.2, 2.2), (-14, -12.8, 2.2)): qw("garage" if b - a > 2 else "door", a, b, 0, h, -.06)
for s in (1, -1): add("gable", [(s * WX, -WY, EAVE), (s * WX, WY, EAVE), (s * WX, 0, APEX)], [(2, 1, 0) if s > 0 else (0, 1, 2)])
# --- roof on steel frames, with purlins, heaters and ducts
for s in (1, -1): add("roof", [(-WX, s * WY, EAVE), (WX, s * WY, EAVE), (WX, 0, APEX), (-WX, 0, APEX)], [(3, 2, 1, 0) if s < 0 else (0, 1, 2, 3)])
rz = lambda y: APEX - (APEX - EAVE) * abs(y) / WY
for k in range(11):
    x = -WX + .3 + k * (2 * WX - .6) / 10
    for s in (1, -1):
        for w, dz, h in ((.26, 0, .03), (.02, .28, .52), (.26, .55, .03)): beam("steel", (x, s * (WY - .3), rz(WY - .3) - .1 - dz), (x, s * .0, rz(0) - .1 - dz), w, h)
        box("steel", x - .13, x + .13, s * (WY - .02), s * (WY - .5), 0, EAVE - .1)
for k in range(1, 12):
    for s in (1, -1): y = s * k * 2.0; beam("steel", (-WX, y, rz(y) - .12), (WX, y, rz(y) - .12), .07, .18)
for s in (1, -1):
    pipe("duct", [(-38, s * 19.5, 8.3), (38, s * 19.5, 8.3)], .42, 20)
    for k in range(10): pipe("duct", [(-34.2 + k * 7.6, s * 19.5, 8.0), (-34.2 + k * 7.6, s * 19.0, 7.5)], .16, 12); pipe("frame", [(-34.2 + k * 7.6, s * 19.5, 8.6), (-34.2 + k * 7.6, s * 19.5, 9.7)], .012, 4)
    for k in range(6): x = -30 + k * 12; pipe("heater", [(x - 4, s * 16.8, 7.4), (x + 4, s * 16.8, 7.4)], .06, 8); beam("alu", (x - 4.1, s * 16.8, 7.58), (x + 4.1, s * 16.8, 7.58), .5, .03)
lamps = [(-33 + k * 6.6, y) for k in range(11) for y in (-14.5, -7.2, 0, 7.2, 14.5)]
for x, y in lamps:
    z = rz(y) - 1.15; box("lamp_case", x - .62, x + .62, y - .24, y + .24, z, z + .09); box("lamp", x - .56, x + .56, y - .19, y + .19, z - .012, z - .001)
    for d in (-.5, .5): pipe("frame", [(x + d, y, z + .09), (x + d, y, rz(y) - .1)], .008, 4)
# --- banners, flags, scoreboard cases, goal lights
def hang(m, x, y0, y1, z0, z1, s, k, n):                          # a flat cloth facing the ice at one end
    parts.setdefault(m, []).append(([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], [(3, 2, 1, 0) if s > 0 else (0, 1, 2, 3)], (y0, y1, z0, z1, s, k, n)))
hang("canteen", WX - .06, 8.2, 13.6, 2.85, 3.75, 1, 0, 1)
for s in (1, -1):
    for i, y in enumerate((-17, -14.6, -12.2, 12.2, 14.6, 17)): hang("banner", s * (WX - .25), y - .9, y + .9, 5.0, 7.9, s, i + (0 if s > 0 else 6), 12)
    hang("flag", s * (WX - .25), -9.4, -5.8, 6.2, 8.0, s, 0, 1)
    box("dark", s * (WX - .35), s * (WX - .05), -4.2, 4.2, 5.2, 8.6); hang("score", s * (WX - .36), -4.05, 4.05, 5.35, 8.45, s, 0, 1)
    pipe("steel_dark", [(s * 30.35, 0, 1.1), (s * 30.35, 0, 3.35)], .035); pipe("goal_light", [(s * 30.35, 0, 3.35), (s * 30.35, 0, 3.37), (s * 30.35, 0, 3.5), (s * 30.35, 0, 3.55)], .10, 14)
def light_it():
    for x, y in lamps: inside = abs(y) < 13; area((x, y, rz(y) - 1.18), 1.1, .36, 420 if inside else 190, (1, .985, .955))
    for a, b, l_, h in wins: area((WX + .2, (a + b) / 2, (l_ + h) / 2), h - l_, b - a, 60, (1, .72, .42), (0, math.pi / 2, 0))
