"""The rink building: boards, glass, stands, benches, walls, roof and lights, with the light baked in. run.sh arena.py [old|lake|stclaude|minnedosa] [quick] [keep]     The other rinks go to out/ unless you say keep
Blender x = the game's x (along the ice), Blender y = minus the game's z, Blender z = up. Rink sizes match sim/rink.gd."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
import numpy as np, time
t0 = time.time(); QUICK = "quick" in sys.argv; PLACE = next((p for p in ("old", "lake", "stclaude", "minnedosa") if p in sys.argv), "home"); SUF = "" if PLACE == "home" else "_" + PLACE
def log(*a): print("BUILD arena", round(time.time() - t0, 1), *a, flush=True)
clear()
HX, HY, CR, GT = 30.0, 12.5, 8.5, 3.2
WX, WY, EAVE, APEX = 42.0, 24.0, 8.6, 14.6
TALL = 1.5                                  # the wall behind the benches
GONE = set()                                # parts this place does without
GLASSY = PLACE not in ("old", "lake")          # glass all the way round
WALL_ADS = []                                  # signs on the walls: (which one, middle, along, facing, size)
def glass_at(p): return GLASSY or PLACE == "old" and abs(p[0]) < HX - CR + .1        # the other two have wire or netting round the ends
def fence_at(p): return not GLASSY and abs(p[0]) >= HX - CR - .1
parts = {}                                  # material -> list of (verts, faces)
def add(m, vs, fs): parts.setdefault(m, []).append((vs, fs))
def box(m, x0, x1, y0, y1, z0, z1):
    x0, x1 = sorted((x0, x1)); y0, y1 = sorted((y0, y1))
    add(m, [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
def beam(m, a, b, w, h):                    # a box between two points, w wide, h deep
    a, b = Vector(a), Vector(b); d = (b - a).normalized(); s = d.cross(Vector((0, 0, 1))); s = s.normalized() if s.length > .01 else Vector((1, 0, 0)); u = s.cross(d)
    vs = [tuple(p + s * i * w / 2 + u * j * h / 2) for p in (a, b) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    fs = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]; p, q, r = (Vector(vs[k]) for k in (4, 5, 6))
    add(m, vs, fs if (q - p).cross(r - q).dot(d) > 0 else [tuple(reversed(f)) for f in fs])                     # outside out: inside out they stay black
def pipe(m, pts, r, n=8):
    vs, fs = [], []; pts = [Vector(p) for p in pts]
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); s = d.cross(Vector((0, 0, 1))); s = s.normalized() if s.length > .01 else Vector((1, 0, 0)); u = s.cross(d)
        for k in range(n): a = math.tau * k / n; vs.append(tuple(p + s * math.cos(a) * r + u * math.sin(a) * r))
    for i in range(len(pts) - 1):
        for k in range(n): fs.append((i * n + k, i * n + (k + 1) % n, i * n + n + (k + 1) % n, i * n + n + k))
    add(m, vs, fs)
def outline(g, step=1.0):
    out = []; cs = [(HX - CR, HY - CR), (-(HX - CR), HY - CR), (-(HX - CR), -(HY - CR)), (HX - CR, -(HY - CR))]; r = CR + g
    for c in range(4):
        for s in range(17): a = math.pi / 2 * (c + s / 16); out.append((cs[c][0] + math.cos(a) * r, cs[c][1] + math.sin(a) * r))
        n = cs[(c + 1) % 4]; a = math.pi / 2 * (c + 1); f = (n[0] + math.cos(a) * r, n[1] + math.sin(a) * r); l = out[-1]; k = int(math.dist(l, f) / step)
        for s in range(1, k): out.append((l[0] + (f[0] - l[0]) * s / k, l[1] + (f[1] - l[1]) * s / k))
    return out
# --- the penalty boxes have a door in the boards, between two of the signs (view/box_gate.gd swings it). x from GX0 to GX1 on both sides, same as BOX_GATE in sim/rink.gd
GX0, GX1, SLIT = 2.64, 3.56, .012
def in_gate(x, y): return y > HY - 1 and GX0 - .001 < abs(x) < GX1 + .001
def cut(ps):                                # the same points, plus one on each side of both doors
    out = []
    for i, p in enumerate(ps):
        q = ps[(i + 1) % len(ps)]; out.append(p)
        if p[1] > HY - 1 and abs(p[1] - q[1]) < 1e-6 and p[0] > q[0]:
            for x in (GX1, GX0, -GX0, -GX1):
                if q[0] + 1e-4 < x < p[0] - 1e-4: out.append((x, p[1]))
    return [p for p in out if not (p[1] > HY - 1 and GX0 + .001 < abs(p[0]) < GX1 - .001)]
def side_of(x): return "_gate_r" if x > 0 else "_gate_l"
def loop_wall(m, prof):                     # a profile of (outward, height) swept round the rink
    ps = [cut(outline(g)) for g, _ in prof]; n = len(ps[0])
    holes = [k for k in range(n) if in_gate(*ps[0][k]) and in_gate(*ps[0][(k + 1) % n]) and ps[0][k][0] * ps[0][(k + 1) % n][0] > 0]
    assert len(holes) == 2, holes
    vs = [(p[0], p[1], z) for ring, (_, z) in zip(ps, prof) for p in ring]
    add(m, vs, [(r * n + k, r * n + n + k, r * n + n + (k + 1) % n, r * n + (k + 1) % n) for r in range(len(prof) - 1) for k in range(n) if k not in holes])
    for k in holes:                         # and that bit is the door, a hair narrower than the hole
        a, b = ps[0][k][0] - SLIT, ps[0][k + 1][0] + SLIT; g = [(x, p[k][1], z) for p, (_, z) in zip(ps, prof) for x in (a, b)]
        add(m + side_of(a), g, [(r * 2, r * 2 + 2, r * 2 + 3, r * 2 + 1) for r in range(len(prof) - 1)])
# --- boards: white panels, yellow kickplate, blue cap rail, framing behind
loop_wall("kick", [(0, 0), (0, .19), (.012, .2)]); loop_wall("board", [(.012, .2), (.012, 1.05)]); loop_wall("cap", [(.012, 1.05), (-.012, 1.06), (-.012, 1.098), (0, 1.11), (.15, 1.11), (.16, 1.098), (.16, 1.05), (.12, 1.05)])
loop_wall("boardback", [(.12, 1.05), (.12, 0)])
pn = outline(.14, 2.0); 
for i, p in enumerate(pn):
    if i % 2 == 0 and not in_gate(p[0], p[1]): q = outline(.24, 2.0)[i]; beam("frame", (p[0], p[1], 0), (p[0], p[1], 1.06), .05, .07); beam("frame", (q[0], q[1], .02), (p[0], p[1], .8), .04, .04)
def on_side(p): return abs(p[1]) > HY - .5 and abs(p[0]) < 15.5
gl = outline(.07, 1.2); lastp = None
for i, p in enumerate(gl):                                # glass posts; it's lower in front of the benches
    if i % 2 == 0 or not (abs(p[0]) < HX - CR): 
        if i % 2 == 0: top = GT if not (p[1] < 0 and abs(p[0]) < 14.2) else 1.1; 
        if i % 2 == 0 and top > 1.2 and not in_gate(p[0], p[1]) and (glass_at(p) or fence_at(p)): beam("alu" if glass_at(p) else "post", (p[0], p[1], 1.1), (p[0], p[1], top + .02), *((.035, .05) if glass_at(p) else (.05, .06)))
for s in (1, -1):                                         # door posts, the ends of the boards beside the hole, and the door itself: its edges, hinges and a latch
    w = side_of(s)
    for x in (GX0, GX1):
        o = -1 if x == GX0 else 1; X = s * (x + o * .02); PLACE != "lake" and beam("alu", (X, HY + .07, 1.1), (X, HY + .07, GT + .02), .035, .05)
        box("boardback", s * x, s * (x + o * .004), HY + .002, HY + .12, 0, 1.05); d = x - o * SLIT; box("boardback" + w, s * d, s * (d - o * .004), HY + .004, HY + .118, .02, 1.05)
        if PLACE != "lake": beam("alu" + w, (s * (d - o * .02), HY + .07, 1.11), (s * (d - o * .02), HY + .07, GT), .03, .04)
    if PLACE != "lake": beam("alu" + w, (s * (GX0 + SLIT), HY + .07, GT), (s * (GX1 - SLIT), HY + .07, GT), .03, .04)
    for z in (.25, .85): pipe("steel_dark" + w, [(s * GX0, HY + .135, z - .06), (s * GX0, HY + .135, z + .06)], .022, 8); box("steel_dark" + w, s * (GX0 + .01), s * (GX0 + .30), HY + .12, HY + .132, z - .03, z + .03)
    box("steel_dark" + w, s * (GX1 - .24), s * (GX1 - .02), HY + .12, HY + .145, .93, .97); box("steel_dark" + w, s * (GX1 - .26), s * (GX1 - .23), HY + .12, HY + .18, .89, 1.01)
# --- what is round the ice: hall_home.py, hall_old.py and so on, one for each
exec(compile(open(os.path.join(HERE, "hall_%s.py" % PLACE), encoding="utf8").read(), "hall_%s.py" % PLACE, "exec"))
# --- benches (game's +z side = Blender -y) and penalty boxes with the timekeeper (other side)
for s in (1, -1):
    x0, x1 = s * 2.2, s * 13.2
    box("mat", x0, x1, -12.66, -14.0, 0, .16); box("wood", x0 + s * .3, x1 - s * .3, -13.52, -13.84, .56, .61); box("boardback", x0, x1, -13.98, -14.06, 0, TALL)
    for k in range(6): x = x0 + s * (.6 + k * 1.95); box("steel_dark", x - .03, x + .03, -13.58, -13.78, .16, .56)
    for x in (x0, x1): box("board", x - .04, x + .04, -12.66, -14.0, 0, 1.12)
    for k in range(9): x = x0 + s * (1 + k * 1.1); pipe("bottle", [(x, -12.60, 1.115), (x, -12.60, 1.25), (x, -12.60, 1.255), (x, -12.60, 1.30)], .033, 10)
    x0, x1 = s * 1.6, s * 5.6                                    # penalty box
    box("boardback", x0, x1, 12.66, 14.0, 0, .16); box("wood", s * 3.1, x1 - s * .1, 13.52, 13.84, .56, .61); box("boardback", x0, x1, 13.98, 14.06, 0, TALL)
    for x in (x0, x1): box("board", x - .04, x + .04, 12.66, 14.0, 0, 1.12)
box("mat", -1.5, 1.5, 12.66, 14.0, 0, .16); box("wood", -1.3, 1.3, 12.8, 13.3, .86, .9); box("boardback", -1.3, 1.3, 12.8, 12.84, .16, .86); box("dark", -.5, 0, 12.95, 13.15, .9, 1.12); box("dark", .3, .9, 12.9, 13.2, .9, .93)
# --- make the meshes; UVs are in metres on whichever way each face points
objs = {}
TONE = {"kick": (.85, .55, .04), "board": (.86, .87, .88), "cap": (.03, .10, .33), "boardback": (.5, .5, .5), "frame": (.35, .37, .4), "alu": (.6, .62, .65), "floor": (.33, .34, .36), "mat": (.05, .05, .055), "concrete": (.36, .36, .36),
    "edge": (.75, .5, .05), "seat": (.05, .13, .34), "steel_dark": (.08, .08, .09), "rail": (.05, .12, .3), "wood": (.45, .3, .16), "bottle": (.7, .72, .75), "dark": (.02, .02, .025), "block": (.78, .79, .78), "block_blue": (.06, .15, .36), "band": (.8, .55, .06),
    "lobby": (.1, .08, .05), "canteen": (.6, .1, .06), "garage": (.55, .57, .58), "door": (.12, .2, .4), "gable": (.72, .73, .74), "roof": (.80, .81, .82), "steel": (.76, .77, .78), "duct": (.55, .57, .6), "heater": (.3, .2, .15), "lamp_case": (.7, .7, .7),
    "goal_red": (.5, .03, .03), "lit": (.75, .8, .85), "lamp": (1, 1, 1), "banner": (.3, .3, .35), "flag": (.8, .3, .3), "score": (.02, .02, .02), "goal_light": (.5, .02, .02)}
TONE.update(TONE_MORE if PLACE != "home" else {})
def base(m): return m.split("_gate_")[0]
for m, lst in parts.items():
    vs, fs, uv = [], [], []
    for it in lst:
        n = len(vs); vs += it[0]
        for f in it[1]: fs.append(tuple(i + n for i in f)); uv.append(it[2] if len(it) > 2 else None)
    me = bpy.data.meshes.new(m); me.from_pydata(vs, [], fs); me.update(); o = link(me, m); l = me.uv_layers.new(name="UVMap"); objs[m] = o
    for p, special in zip(me.polygons, uv):
        nn = p.normal; ax = max(range(3), key=lambda i: abs(nn[i]))
        for c, li in enumerate(p.loop_indices):
            v = me.vertices[me.loops[li].vertex_index].co
            if special and special[0] == "words": _, x0, x1, z0, z1, k, sd = special; q = v.x if abs(v.x - x0) < 9 and m == "mwords" and abs(nn[1]) > .5 else v.y; u = (q - x0) / (x1 - x0); l.data[li].uv = ((1 - u) if abs(nn[1]) > .5 and nn[1] > 0 else u, (3 - k + (v.z - z0) / (z1 - z0)) / 4)
            elif special: y0, y1, z0, z1, sd, k, n = special; u = (v.y - y0) / (y1 - y0); l.data[li].uv = ((k + (1 - u if sd > 0 else u)) / n, (v.z - z0) / (z1 - z0))   # reads the right way from the ice
            else: l.data[li].uv = ((v.y, v.z) if ax == 0 else ((v.x, v.z) if ax == 1 else (v.x, v.y)))
    if m in ("rail", "duct", "bottle", "heater", "goal_light"): smooth(o)
    mat(o, m, TONE[base(m)], .6)
if "lamp" in objs: objs["lamp"].data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0
# boards on straight parts: advert panels, uv = one slot of the sign sheet
ads = []; NAD = 12; vs, fs, uvl = [], [], []
def ad(k, c, along, n, big=1.0):
    c, along, n = Vector(c), Vector(along), Vector(n); i = len(vs); w, h = 2.6 * big, .36 * big
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)): vs.append(tuple(c + along * a * w + Vector((0, 0, 1)) * b * h)); uvl.append(((a + 1) / 2, (NAD - 1 - k % NAD + (b + 1) / 2) / NAD))
    fs.append((i, i + 1, i + 2, i + 3))
for s in (1, -1):
    for i in range(7):
        if WALL_ADS: continue
        if PLACE != "home" and (i * 3 + (s > 0)) % (3 if PLACE == "old" else 4) != 0: continue             # a few of the boards were never sold
        ad(i * (1 if s > 0 else 5) + (0 if s > 0 else 3), ((-18.6 + i * 6.2) * s, s * (HY + .008), .63), (s, 0, 0), (0, -s, 0))
    if PLACE == "home": ad(4 if s > 0 else 9, (s * (HX + .008), 0, .63), (0, -s, 0), (-s, 0, 0))
for e in WALL_ADS: ad(*e)
me = bpy.data.meshes.new("ads"); me.from_pydata(vs, [], fs); objs["ads"] = o = link(me, "ads"); l = me.uv_layers.new(name="UVMap")
for li, lp in enumerate(me.loops): l.data[li].uv = uvl[lp.vertex_index]
mat(o, "ads", (.7, .7, .7))
# glass, on its own
p = outline(.07, 1.2); vs, fs, uvl = [], [], []; doors = {}
def pane(a, b, u0, u1):
    n = len(vs); vs.extend([(a[0], a[1], 1.1), (b[0], b[1], 1.1), (b[0], b[1], GT), (a[0], a[1], GT)]); fs.append((n, n + 1, n + 2, n + 3)); uvl.extend([(u0, 0), (u1, 0), (u1, 1), (u0, 1)])
for i in range(len(p)):
    a, b = p[i], p[(i + 1) % len(p)]
    if a[1] < 0 and b[1] < 0 and abs(a[0]) < 14.2 and abs(b[0]) < 14.2 and abs(a[1]) > 12: continue
    if not glass_at(((a[0] + b[0]) / 2, 0)): continue
    if a[1] > HY - 1 and abs(a[1] - b[1]) < 1e-6:         # beside the doors it stops
        xs = [a[0]] + [x for x in (GX1, GX0, -GX0, -GX1) if b[0] + 1e-4 < x < a[0] - 1e-4] + [b[0]]
        for x0, x1 in zip(xs, xs[1:]):
            if not in_gate((x0 + x1) / 2, a[1]): pane((x0, a[1]), (x1, a[1]), i + (a[0] - x0) / (a[0] - b[0]), i + (a[0] - x1) / (a[0] - b[0]))
        continue
    pane(a, b, i, i + 1)
me = bpy.data.meshes.new("glass"); me.from_pydata(vs, [], fs); objs["glass"] = g = link(me, "glass"); l = me.uv_layers.new(name="UVMap")
for li, lp in enumerate(me.loops): l.data[li].uv = uvl[lp.vertex_index]
smooth(g); mat(g, "glass", (.8, .9, 1)); g.hide_render = True
if not GLASSY:                                            # wire or netting round the ends: its uv is in metres
    vs, fs, uvl = [], [], []; run = 0.0
    for i in range(len(p)):
        a, b = p[i], p[(i + 1) % len(p)]; w_ = math.dist(a, b)
        if fence_at(((a[0] + b[0]) / 2, 0)): n = len(vs); vs.extend([(a[0], a[1], 1.1), (b[0], b[1], 1.1), (b[0], b[1], GT), (a[0], a[1], GT)]); fs.append((n, n + 1, n + 2, n + 3)); uvl.extend([(run, 1.1), (run + w_, 1.1), (run + w_, GT), (run, GT)])
        run += w_
    me = bpy.data.meshes.new("fence"); me.from_pydata(vs, [], fs); objs["fence"] = f_ = link(me, "fence"); l = me.uv_layers.new(name="UVMap")
    for li, lp in enumerate(me.loops): l.data[li].uv = uvl[lp.vertex_index]
    mat(f_, "fence", (.3, .3, .3)); f_.hide_render = True
if PLACE == "lake": bpy.data.objects.remove(objs.pop("glass"))
for s in (1, -1):
    if PLACE == "lake": break
    nm = "glass" + side_of(s); a, b = max(s * GX0, s * GX1) - .03, min(s * GX0, s * GX1) + .03; y = HY + .07
    me = bpy.data.meshes.new(nm); me.from_pydata([(a, y, 1.1), (b, y, 1.1), (b, y, GT), (a, y, GT)], [], [(0, 1, 2, 3)]); objs[nm] = g = link(me, nm); l = me.uv_layers.new(name="UVMap")
    for li, uv in enumerate(((.05, 0), (.8, 0), (.8, 1), (.05, 1))): l.data[li].uv = uv
    mat(g, nm, (.8, .9, 1)); g.hide_render = True
# the ice itself
bpy.ops.mesh.primitive_plane_add(size=1); ice = bpy.context.active_object; ice.name = "ice"; ice.scale = (60.3, 25.3, 1); bpy.ops.object.transform_apply(scale=True); mat(ice, "ice", (.80, .84, .88), .2); objs["ice"] = ice
log("meshes", sum(len(o.data.polygons) for o in objs.values()))
# --- light it
sc = bpy.context.scene; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[1].default_value = 0
def area(loc, sx, sy, e, col=(1, 1, 1), rot=(0, 0, 0)):
    d = bpy.data.lights.new("a", "AREA"); d.shape = "RECTANGLE"; d.size, d.size_y, d.energy, d.color = sx, sy, e, col; o = bpy.data.objects.new("a", d); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = rot; return o
light_it()
sc.render.engine = "CYCLES"; c = sc.cycles; c.max_bounces = 6; c.diffuse_bounces = 5; c.use_denoising = False; c.sample_clamp_indirect = 8
pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "OPTIX"; pr.get_devices()
for d in pr.devices: d.use = d.type == "OPTIX"
c.device = "GPU"
# groups that share one light picture
SKIP = {"glass", "fence", "lamp", "lobby", "score", "goal_light"}
GROUPS = {"hall": (["floor", "block", "block_blue", "band", "gable", "roof", "garage", "door", "canteen", "banner", "flag", "steel", "duct", "dark"], 2048), "stands": (["concrete", "seat", "edge", "steel_dark", "rail", "mat", "wood", "bottle", "frame", "alu", "heater", "lamp_case", "goal_red", "lit"], 2048),
    "rink": (["board", "kick", "cap", "boardback", "ads"], 1024), "ice": (["ice"], 1024)}
if PLACE != "home":                                       # which parts there are depends on the place
    small = {"board", "kick", "cap", "boardback", "ads"}; sides = [n for n in objs if "_gate_" not in n and n not in SKIP | small | {"ice"} | UNLIT]
    big = [n for n in HALL if n in sides]; GROUPS = {"hall": (big, 2048 if PLACE in ("lake", "stclaude") else 1024), "stands": ([n for n in sides if n not in HALL], 1024), "rink": ([n for n in objs if n in small], 1024), "ice": (["ice"], 1024)}
KEEP = PLACE == "home" or "keep" in sys.argv
LM = os.path.join(HERE, "..", "..", "assets", "arena" + SUF) if KEEP else os.path.join(HERE, "out", "arena" + SUF); os.makedirs(LM, exist_ok=True); res = {}
for g_, (names, size) in GROUPS.items():
    if QUICK: size //= 2
    names = names + [n for n in objs if "_gate_" in n and base(n) in names]; os_ = [objs[n] for n in names]
    for o in os_:
        o.data.uv_layers.new(name="UV2"); o.data.uv_layers.active = o.data.uv_layers["UV2"]
    active(os_[0]); [o.select_set(True) for o in os_]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    if g_ == "ice": bpy.ops.uv.reset()
    else:
        bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.0008, scale_to_bounds=False); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0045, margin_method="FRACTION", rotate=True)      # further apart than the edges below reach, or a dark part leaves smudges on the next one
    bpy.ops.object.mode_set(mode="OBJECT")
    if PLACE == "lake" and g_ == "hall": [flat_uv(o) for o in os_]
    im = bpy.data.images.new("lm_" + g_, size, size, float_buffer=True, alpha=False); im.colorspace_settings.name = "Non-Color"
    for o in os_:
        nt = o.data.materials[0].node_tree; n = nt.nodes.new("ShaderNodeTexImage"); n.image = im; nt.nodes.active = n
        for x in nt.nodes: x.select = x == n
    c.samples = (24 if QUICK else 220) if g_ != "ice" else (32 if QUICK else 300)
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=2, use_clear=True); res[g_] = im; log("baked", g_)
px = {}
for g_, im in res.items(): a = np.empty(im.size[0] * im.size[1] * 4, "f4"); im.pixels.foreach_get(a); px[g_] = a.reshape(im.size[1], im.size[0], 4)[::-1, :, :3]
LEVEL = globals().get("BRIGHT", 1.0); ref = float(np.median(px["ice"])); log("ice level", ref)
def soft(a, n):                                       # small edge-keeping blur to calm the last of the noise
    for _ in range(n):
        s = a.copy(); k = np.ones(a.shape[:2] + (1,), "f4")
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            b = np.roll(a, (dy, dx), (0, 1)); w = np.exp(-((b - a).sum(2, keepdims=True) / (.06 * ref)) ** 2); s += b * w; k += w
        a = s / k
    return a
def grow(a, n):                                       # what caught nothing at all takes after what's beside it
    for _ in range(n):
        dark = a.sum(2) <= 0; s = np.zeros_like(a); k = np.zeros(a.shape[:2] + (1,), "f4")
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)): b = np.roll(a, (dy, dx), (0, 1)); w = (b.sum(2, keepdims=True) > 0).astype("f4"); s += b * w; k += w
        a = np.where(dark[..., None], s / np.maximum(k, 1), a)
    return a
for g_, a in px.items():
    a = soft(grow(a, 4), 3) / ref * LEVEL
    if g_ == "rink": a = np.maximum(a, .42)                       # tiny slivers catch no light in the bake
    e = np.clip(np.sqrt(np.clip(a, 0, 4) / 4), 0, 1)                 # stored as the root of light / 4
    out = bpy.data.images.new("o_" + g_, a.shape[1], a.shape[0], alpha=False); out.colorspace_settings.name = "Non-Color"
    b = np.ones(a.shape[:2] + (4,), "f4"); b[:, :, :3] = e[::-1]; out.pixels.foreach_set(b.ravel()); out.filepath_raw = os.path.join(LM, "light_%s.png" % g_); out.file_format = "PNG"; out.save()
log("light saved")
# --- the view from centre ice, used for reflections and soft light on the players
for m, col, st in LIT if PLACE != "home" else (("lamp", (1, .985, .955), 38.0), ("lobby", (1, .72, .42), 2.2), ("score", (.1, .1, .12), 1)):
    b = objs[m].data.materials[0].node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = st * ref
cam = bpy.data.objects.new("pano", bpy.data.cameras.new("pano")); sc.collection.objects.link(cam); cam.location = (0, 0, 1.6); cam.rotation_euler = (math.pi / 2, 0, 0); cam.data.type = "PANO"
cam.data.panorama_type = "EQUIRECTANGULAR"; sc.camera = cam; sc.render.resolution_x, sc.render.resolution_y = 1024, 512; c.samples = 32 if QUICK else 160; c.use_denoising = True
for o in sc.objects:
    if o.type == "LIGHT": o.visible_camera = False
sc.render.image_settings.file_format = "HDR"; sc.view_settings.view_transform = "Raw" if "Raw" in [x.identifier for x in type(sc.view_settings).bl_rna.properties["view_transform"].enum_items] else "Standard"; sc.view_settings.exposure = math.log2(1 / ref)
sc.render.filepath = os.path.join(LM, "around.hdr"); bpy.ops.render.render(write_still=True); log("panorama")
# a normal picture, to look at
cam.data.type = "PERSP"; cam.data.lens = 22; cam.location = (-34, 0, 9.5); cam.rotation_euler = (Vector((4, 0, 0)) - Vector(cam.location)).to_track_quat("-Z", "Y").to_euler()
sc.render.image_settings.file_format = "PNG"; sc.view_settings.view_transform = "Standard"; sc.view_settings.exposure = math.log2(.62 / ref); sc.render.resolution_x, sc.render.resolution_y = 1600, 900; c.samples = 32
sc.render.filepath = os.path.join(HERE, "out", "arena%s.png" % SUF); bpy.ops.render.render(write_still=True)
export(list(objs.values()), os.path.join(OUT if KEEP else os.path.join(HERE, "out"), "arena%s.glb" % SUF)); log("exported")
