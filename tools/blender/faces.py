"""Face shapes for player.py: blinking, expressions and different-looking people. On its own it draws a sheet of them:
bash run.sh faces.py m|f [shape ...]   -> out/faces_m.png"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
ALL = os.path.join(HERE, "home/extensions/blender_org/mpfb/data/targets")
def both(what, w): a, b = what.split("*"); return {a + "left" + b: w, a + "right" + b: w}
def sides(what, w): return {what.replace("*", "l"): w, what.replace("*", "r"): w}
U = "expression/units/caucasian/"
# how everybody looks when nothing's going on: lids a little lower and the mouth not turned down
CALM = {**both(U + "eye-*-closure", .03), U + "mouth-corner-puller": .20}
SHAPES = {
 "blink": both(U + "eye-*-closure", .86),
 "smile": {U + "mouth-corner-puller": .85, U + "mouth-open": .30, U + "mouth-parling": .45, **both(U + "eye-*-slit", .30), **both(U + "eyebrows-*-up", .25)},
 "effort": {**both(U + "eyebrows-*-down", .75), **both(U + "eye-*-slit", .40), U + "mouth-retraction": .45, U + "mouth-part-later": .55, U + "nose-compression": .35},
 "pant": {U + "mouth-open": .42, **both(U + "eyebrows-*-inner-up", .30)},
 "upset": {**both(U + "eyebrows-*-inner-up", .80), U + "mouth-depression": .60, U + "mouth-compression": .35, **both(U + "eye-*-closure", .12)},
}
def people(kind):
    s = "female" if kind == "f" else "male"; m = "macrodetails/%s-" + s + "-young"
    return {"kin_a": {m % "african": .8, m % "caucasian": -.8}, "kin_b": {m % "asian": .8, m % "caucasian": -.8},
            "square": {"head/head-square": .6, "chin/chin-width-incr": .5, **sides("cheek/*-cheek-bones-incr", .4), "nose/nose-scale-horiz-incr": .4, "mouth/mouth-scale-horiz-incr": .35},
            "long": {"head/head-oval": .7, "chin/chin-height-incr": .4, "nose/nose-scale-vert-incr": .45, "nose/nose-hump-incr": .5, **sides("cheek/*-cheek-inner-decr", .5), "mouth/mouth-lowerlip-volume-incr": .3},
            "heavy": {"head/head-fat-incr": 1.0, **sides("cheek/*-cheek-volume-incr", .8), "neck/neck-double-incr": .9, "chin/chin-width-incr": .5, "neck/neck-scale-horiz-incr": .8, "neck/neck-scale-depth-incr": .5},
            "slim": {"head/head-fat-decr": .8, **sides("cheek/*-cheek-volume-decr", .6), **sides("cheek/*-cheek-inner-decr", .5), "neck/neck-scale-horiz-decr": .5, "chin/chin-width-decr": .3}}
WEIGHT = ["heavy", "slim"]                           # these go all the way round the jaw and down the neck

def load(base, ts):
    keys = []
    for t, w in ts.items():
        k = T.load_target(base, os.path.join(ALL, t + ".target.gz"), weight=0.0, name="_f%d" % len(base.data.shape_keys.key_blocks if base.data.shape_keys else [])); k.slider_min = -2; k.slider_max = 2; k.value = w; keys.append(k.name)
    return keys

def points(base):
    k = base.shape_key_add(name="_mix", from_mix=True); co = [d.co.copy() for d in k.data]; base.shape_key_remove(k); return co

def number_points(base):
    """Give each point its number, so a cut-down copy still knows who is who."""
    a = base.data.attributes.new("src", "INT", "POINT")
    for i in range(len(base.data.vertices)): a.data[i].value = i

def measure(base, kind, worn, front, jaw=None):
    """How far every point moves for each shape: {shape: (body moves, [moves of each worn thing])}. front(co) = 0 to 1, how much face there is."""
    from bl_ext.blender_org.mpfb.services.clothesservice import ClothesService as C
    def now():
        for o in worn: C.fit_clothes_to_human(o, base, set_parent=False)
        return points(base), [[v.co.copy() for v in o.data.vertices] for o in worn]
    p0, w0 = now(); out = {}
    for nm, ts in {**SHAPES, **people(kind)}.items():
        keys = load(base, ts); p1, w1 = now(); k = nm in SHAPES
        f = (lambda a, b: b - a) if k else (lambda a, b: (b - a) * front(a))
        shift = Vector() if k else sum((p1[i] - p0[i] for i in range(0, len(p0), 7) if front(p0[i]) > .9), Vector()) / max(1, sum(1 for i in range(0, len(p0), 7) if front(p0[i]) > .9))      # only the shape, not a different height
        g = f if k else (lambda a, b, s=shift: (b - a - s) * front(a))
        out[nm] = ([g(a, b) for a, b in zip(p0, p1)], [[g(a, b) for a, b in zip(x, y)] for x, y in zip(w0, w1)])
        for n in keys: base.shape_key_remove(base.data.shape_keys.key_blocks[n])
        if nm in WEIGHT and jaw: out[nm] = ([(b - a - shift) * jaw(a) for a, b in zip(p0, p1)], [[(b - a - shift) * jaw(a) for a, b in zip(x, y)] for x, y in zip(w0, w1)])
    now(); return out

def eyeballs(o):
    """Middle of each eye: {side: (middle, radius)}, side = 1 or -1."""
    r = {}
    for s in (1, -1):
        p = [v.co for v in o.data.vertices if v.co.x * s > 0]; lo = Vector([min(c[i] for c in p) for i in range(3)]); hi = Vector([max(c[i] for c in p) for i in range(3)])
        rad = (hi.x - lo.x) / 2; r[s] = (Vector(((lo.x + hi.x) / 2, lo.y + rad, (lo.z + hi.z) / 2)), rad)
    return r

def add_shapes(o, moves):
    """moves: {shape: [Vector per point]}. Shapes that hardly move anything are left out."""
    o.shape_key_add(name="Basis"); n = []
    for nm, mv in moves.items():
        if max((m.length for m in mv), default=0) < .0002: continue
        k = o.shape_key_add(name=nm, from_mix=False); n.append(nm)
        for i, m in enumerate(mv): k.data[i].co = o.data.vertices[i].co + m
    print("BUILD shapes", o.name, len(o.data.vertices), n, flush=True)

def near_moves(o, src, moves):
    """For things that sit on the skin, like a chin strap: move with the nearest bits of it."""
    from mathutils.kdtree import KDTree
    t = KDTree(len(src)); [t.insert(c, i) for i, c in enumerate(src)]; t.balance(); near = [t.find_n(v.co, 4) for v in o.data.vertices]
    return {nm: [sum((mv[i] / (d + .002) for _, i, d in n), Vector()) / sum(1 / (d + .002) for _, _, d in n) for n in near] for nm, mv in moves.items()}

def teeth(asset, asset_moves, lips, lip_moves, tris):
    """A clean top row of teeth just behind the lips. The kit's own set has thousands of points and hides its top row; a bottom row pokes through the lip. Returns (thing, moves)."""
    front = min(p.y for p in asset) + .0015; near = front + .012; lipy = min(c.y for c in lips if abs(c.x) < .006 and c.y < near and abs(c.z - sum(p.z for p in asset) / len(asset)) < .012); NT = 10; per = 6; N1 = NT * per + 1
    def skin(nm): return BVHTree.FromPolygons([c + lip_moves[nm][i] if nm else c for i, c in enumerate(lips)], tris)
    def first(t, x, z): h = t.ray_cast(Vector((x, lipy - .05, z)), Vector((0, 1, 0))); return h[0].y if h[0] else 9
    moods = {n: skin(n) for n in ("smile", "effort", "pant", None)}; zm = sum(p.z for p in asset) / len(asset)
    gap = {n: [z for z in (zm + k * .0004 for k in range(-80, 60)) if first(moods[n], .0005, z) > lipy + .013] for n in ("smile", "effort", "pant")}      # where you can see into the mouth
    top = max(max(g) for g in gap.values()) + .0035; bot = max(gap["smile"]) - .0072; vs = []; fs = []; row = []
    print("BUILD mouth opens", {n: (round(min(g), 4), round(max(g), 4)) for n, g in gap.items()}, "lips", round(lipy, 4), "teeth from", round(top, 4), "to", round(bot, 4), flush=True)
    for j in range(5):
        k = j / 4
        for i in range(N1):
            u = i / (N1 - 1); a = (u - .5) * 2.4; f = (u * NT) % 1; bulge = .0009 * math.sin(math.pi * f) ** .5; edge = .0011 * abs(2 * f - 1) ** 3 + .0012 * abs(a) ** 2      # each tooth is a little round, with rounded corners
            vs.append((math.sin(a) * (.0225 + bulge), front + .028 - math.cos(a) * (.028 + bulge) - .0008 * math.sin(math.pi * k), top + (bot - top) * k + edge * (k == 1))); row.append((f, k))
    for j in range(4):
        for i in range(N1 - 1): q = j * N1 + i; fs.append((q, q + N1, q + N1 + 1, q + 1))
    # stay behind the lips in every mood, but in front of the lining you see when the mouth's open
    out = []
    for x, y, z in vs:
        h = [first(t, x, z) for t in moods.values()]; lip = [q for q in h if q <= lipy + .010 + abs(x) * .4]; far = [q for q in h if lipy + .010 + abs(x) * .4 < q < 9]
        out.append((max((q + .0045 for q in lip), default=-9), min((q - .0015 for q in far), default=9)))
    pull = [min([0] + [out[j * N1 + i][1] - vs[j * N1 + i][1] for j in range(5)]) for i in range(N1)]; pull = [min(pull[i], pull[-1 - i]) for i in range(N1)]
    for _ in range(4): pull = [(pull[max(0, i - 1)] + pull[i] + pull[min(N1 - 1, i + 1)]) / 3 for i in range(N1)]
    print("BUILD teeth forward (mm)", [round(-1000 * p, 1) for p in pull[::5]], flush=True)
    vs = [(x, max(y + pull[i % N1], out[i][0]), z) for i, (x, y, z) in enumerate(vs)]
    q = len(vs)                                              # the dark at the back of the mouth, or you'd see the collar through it
    for j in range(4):
        for i in range(7): a = (i / 6 - .5) * 2.6; vs.append((math.sin(a) * .026, front + .036 - math.cos(a) * .014, top + .004 - j * .014)); row.append((-1, 0))
    fs += [(q + j * 7 + i, q + j * 7 + 7 + i, q + j * 7 + 8 + i, q + j * 7 + 1 + i) for j in range(3) for i in range(6)]
    me = bpy.data.meshes.new("Teeth"); me.from_pydata(vs, [], fs); o = link(me, "Teeth"); smooth(o); at = iter(row)
    def shade(co, n): 
        f, k = next(at)
        if f < 0: return (.09, .03, .03)
        s = (.78 + .22 * min(1, 5 * min(f, 1 - f))) * (1 - .45 * min(1, abs(co.x) / .024) ** 2) * (.7 + .3 * min(1, k * 2))
        return (s, s * .985, s * .94)
    paint(o, shade); lip = near_moves(o, asset, asset_moves)
    return o, {nm: [Vector()] * len(vs) if nm in SHAPES else lip[nm] for nm in asset_moves}

def look_moves(o, turn=.40):
    """One shape turns both eyes toward the figure's left, the other up. Weights from -1 to 1."""
    balls = eyeballs(o); out = {}
    for nm, ax in (("look_x", "Z"), ("look_y", "X")):
        m = Matrix.Rotation(turn if nm == "look_x" else -turn, 3, ax); mv = []
        for v in o.data.vertices: c, _ = balls[1 if v.co.x > 0 else -1]; mv.append(m @ (v.co - c) - (v.co - c))
        out[nm] = mv
    return out

def assets(base):
    """Eyes, brows, lashes and teeth, fitted to this person."""
    r = []
    for path, kind in (("eyes/low-poly/low-poly", "Eyes"), ("eyebrows/eyebrow001/eyebrow001", "Eyebrows"), ("eyelashes/eyelashes01/eyelashes01", "Eyelashes"), ("teeth/teeth_base/teeth_base", "Teeth")):
        r.append(H.add_mhclo_asset(DATA + "/" + path + ".mhclo", base, asset_type=kind, subdiv_levels=0))
    return r

def front_of(base, eyez, facey, chinz):
    def ramp(x, a, b): x = max(0, min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x)
    return lambda co: ramp(facey + .125 - co.y, 0, .06) * ramp(co.z, chinz - .06, chinz + .005) * ramp(eyez + .085 - co.z, 0, .05)

def jaw_of(base, eyez, chinz, neckz):
    """How much a spot changes with weight: all of the lower face and the neck, down to inside the collar, up to the helmet."""
    def ramp(x, a, b): x = max(0, min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x)
    return lambda co: ramp(co.z, neckz - .02, neckz + .035) * ramp(eyez + .035 - co.z, 0, .07)

if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]; kind = a[0]; clear()
    base, rig = human(gender=0.0 if kind == "f" else 1.0, age=.5, muscle=.65, weight=.52, height=.52, proportions=.6)
    load(base, CALM); number_points(base); worn = assets(base); p = points(base)
    body = human_part(base, "body", "body"); top = max(v.co.z for v in body.data.vertices); head = [v.co for v in body.data.vertices if v.co.z > top - .24]
    eyez = eyeballs(worn[0])[1][0].z; facey = min(c.y for c in head); chinz = min(c.z for c in head if c.y < facey + .03)
    print("BUILD eye", round(eyez, 3), "front", round(facey, 3), "chin", round(chinz, 3), [len(o.data.vertices) for o in worn], len(head), flush=True)
    got = measure(base, kind, worn, front_of(base, eyez, facey, chinz), jaw_of(base, eyez, chinz, chinz - .07)); src = [d.value for d in body.data.attributes["src"].data]
    parts = [flat(o, o.name + "_") for o in worn]
    for o in list(bpy.data.objects):
        if o not in parts and o != body: o.hide_render = True
    was = [v.co.copy() for v in parts[3].data.vertices]; parts[3].hide_render = True; tm = {n: got[n][1][3] for n in got}; bm_ = {n: [got[n][0][i] for i in src] for n in got}
    parts[3], tm = teeth(was, tm, [v.co.copy() for v in body.data.vertices], bm_, [tuple(p.vertices) for p in body.data.polygons])
    for n in got: got[n][1][3] = tm[n]
    mat(parts[3], "t", (.9, .88, .8), .4)
    sk = bpy.data.materials.new("s"); sk.use_nodes = True; nt = sk.node_tree; im = nt.nodes.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(os.path.join(HERE, "../../assets/look/skin_%s0.jpg" % kind)); nt.links.new(im.outputs[0], next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    body.data.materials.clear(); body.data.materials.append(sk); smooth(body)
    rest = [v.co.copy() for v in body.data.vertices]; rests = [[v.co.copy() for v in o.data.vertices] for o in parts]; todo = a[1:] or ["calm"] + list(got); pics = []
    for nm in todo:
        for i, v in enumerate(body.data.vertices): v.co = rest[i] + (got[nm][0][src[i]] if nm != "calm" else Vector())
        for o, r, k in zip(parts, rests, range(9)):
            for i, v in enumerate(o.data.vertices): v.co = r[i] + (got[nm][1][k][i] if nm != "calm" else Vector())
        for o in [body] + parts: o.data.update()
        f = os.path.join(HERE, "out", "fc_%s_%s.png" % (kind, nm)); shoot(f, (.16, facey - .75, chinz + .06), (0, facey + .06, chinz + .055), 190, (280, 320), 6); pics.append(f)
    import numpy as np
    ims = []
    for f in pics: im = bpy.data.images.load(f); ims.append(np.array(im.pixels[:]).reshape(320, 280, 4))
    while len(ims) % 5: ims.append(np.zeros((320, 280, 4)))
    rows = [np.concatenate(ims[i:i + 5], 1) for i in range(0, len(ims), 5)]; al = np.concatenate(rows[::-1], 0); h, w = al.shape[:2]
    o = bpy.data.images.new("sheet", w, h); o.pixels = al.ravel().tolist(); o.filepath_raw = os.path.join(HERE, "out", "faces_%s.png" % kind); o.file_format = "PNG"; o.save(); print("BUILD drawn", todo, flush=True)
