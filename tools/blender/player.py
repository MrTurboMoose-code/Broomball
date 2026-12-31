"""Builds a player (body with bones, jersey, pants, gloves, shoes, helmet, cage). blender -b --addons ... -P player.py -- m|f|g"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
import faces, time
kind = sys.argv[sys.argv.index("--") + 1]; t0 = time.time()
def log(*a): print("BUILD", kind, round(time.time() - t0, 1), *a, flush=True)
clear()
P = {"m": dict(gender=1.0, age=.5, muscle=.60, weight=.52, height=.52, proportions=.65),
     "f": dict(gender=0.0, age=.5, muscle=.56, weight=.5, height=.62, proportions=.6),
     "g": dict(gender=1.0, age=.55, muscle=.65, weight=.62, height=.55, proportions=.5)}[kind]
base, rig = human(**P)
faces.load(base, faces.CALM); faces.number_points(base)
J = {b.name: (rig.matrix_world @ b.head_local, rig.matrix_world @ b.tail_local) for b in rig.data.bones}
BONES = list(J)
body = human_part(base, "body", "bodyfull")
suit = human_part(base, "helper-tights", "suit")
for o in (body, suit): o.modifiers.clear(); o.parent = None
def close(bm):
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary]); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return sum(e.is_boundary for e in bm.edges), max(v.co.z for v in bm.verts), max(abs(v.co.x) for v in bm.verts)
print("BUILD closed: open edges, top, reach", edit(suit, close), flush=True)
top = max(v.co.z for v in body.data.vertices); log("height", round(top, 3), "suit", len(suit.data.vertices))
hipz = J["thigh_l"][0].z; kneez = J["thigh_l"][1].z; neckz = J["neck_01"][0].z; bulk = 1.35 if kind == "g" else 1.0
def arm_t(co):
    """0 at the shoulder, 1 at the elbow, 2 at the wrist (whichever arm is nearer), and how far from the arm's line."""
    s = "l" if co.x > 0 else "r"; a, b = J["upperarm_" + s][0], J["lowerarm_" + s][0]; c = J["hand_" + s][0]
    t1 = (co - a).dot(b - a) / (b - a).length_squared; t2 = (co - b).dot(c - b) / (c - b).length_squared
    d1 = (co - a - (b - a) * max(0, min(1, t1))).length; d2 = (co - b - (c - b) * max(0, min(1, t2))).length
    k = ramp(d1 - d2, -.035, .035); return (max(0, min(1, t1)) * (1 - k) + (1 + max(0, min(1.3, t2))) * k, min(d1, d2))
def ramp(x, a, b): x = max(0, min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x)

# what the cloth lies on: the body with light pads
pads = suit.copy(); pads.data = suit.data.copy(); pads.name = "pads"; bpy.context.scene.collection.objects.link(pads)
def pad(co, n):
    t, d = arm_t(co); sh = ramp(.30 - (co - J["upperarm_l" if co.x > 0 else "upperarm_r"][0]).length, 0, .2)
    out = .008 + .006 * sh * bulk + .006 * ramp(.10 - abs(t - 1.0), 0, .1) * (d < .12)
    if co.z < hipz: out = .006 + .009 * bulk * ramp(co.z, .12, .2) * ramp(kneez + .12 - co.z, 0, .08) * (1 if n.y < .3 else .3)
    if kind == "g" and co.z > hipz: out += .012
    return out
puff(pads, pad); remesh(pads, .016, 4)

# --- pants
pants = suit.copy(); pants.data = suit.data.copy(); pants.name = "Pants"; bpy.context.scene.collection.objects.link(pants)
cut(pants, (0, 0, hipz + .13), (0, 0, 1), True)
edit(pants, lambda bm: bmesh.ops.delete(bm, geom=[v for v in bm.verts if abs(v.co.x) > .32], context="VERTS"))
def ploose(co, n):
    s = 1 if co.x > 0 else -1; inside = n.x * s < -.35
    return (.008 if inside and co.z > kneez + .1 else .018 * bulk) * (1 if co.z < hipz + .02 else .55) + .014 * ramp(kneez + .02 - co.z, 0, .22)
puff(pants, ploose); cut(pants, (0, 0, .085), (0, 0, -1), True); remesh(pants, .0155, 7)
cut(pants, (0, 0, .138), (0, 0, -1)); cut(pants, (0, 0, hipz + .11), (0, 0, 1)); biggest(pants); edit(pants, lambda bm: [bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if v.is_boundary], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True) for _ in range(6)] and None); smooth(pants); pants.data.update()
pst = [(v.co.copy(), v.normal.copy()) for v in pants.data.vertices]
cloth(pants, pads, lambda co: ramp(co.z, hipz + .03, hipz + .07), 26, bend=.5, tension=20, grav=.45)
untangle(pants, pads, .003)
puff(pants, lambda co, n: -.013 * ramp(co.z, hipz - .16, hipz - .04)); untangle(pants, suit, .002)
def p1(i):
    c = pst[i][0]; s = "l" if c.x > 0 else "r"; a, k, f = J["thigh_" + s][0], J["calf_" + s][0], J["foot_" + s][0]
    ax = k.lerp(a, max(0, min(1.3, (c.z - k.z) / (a.z - k.z)))) if c.z > k.z else k.lerp(f, (k.z - c.z) / (k.z - f.z))
    d = c - ax; ang = math.atan2(d.y, d.x * (1 if s == "l" else -1)); return (ang / math.pi, c.z)
log("pants", len(pants.data.vertices))

# --- jersey
jersey = suit.copy(); jersey.data = suit.data.copy(); jersey.name = "Jersey"; bpy.context.scene.collection.objects.link(jersey)
def body_room(co, sh): return .032 - .010 * sh + .026 * ramp(hipz + .40 - co.z, 0, .16) + (.026 * max(0, 1 - ((co.z - hipz - .17) / .17) ** 2) if kind == 'f' else 0)      # hangs from the chest and shoulders, with room all the way down: straight past the waist, not in and out again
def loose(co, n):
    t, d = arm_t(co); sh = ramp(.28 - (co - J["upperarm_l" if co.x > 0 else "upperarm_r"][0]).length, 0, .2)
    s = "l" if co.x > 0 else "r"; a = J["upperarm_" + s][0]; pit = ramp(.20 - math.hypot(co.z - (a.z - .13), abs(co.x) - abs(a.x)), 0, .12) * (1 if n.z < .5 else 0)      # close under the arm, or the sleeve melts into the side
    if pit > 0: base = (.018 + .006 * ramp(t, .4, 1.2)) if t > .25 and d < .13 else body_room(co, sh); return base * (1 - pit) + .005 * pit
    if t > .25 and d < .13: return (.018 + .005 * sh + .006 * ramp(t, .4, 1.2)) * (1 + (bulk - 1) * .5)
    return body_room(co, sh) * bulk
puff(jersey, loose)
cut(jersey, (0, 0, hipz - .03), (0, 0, -1), True)
remesh(jersey, .0125, 11)
for s in ("l", "r"):
    e, w = J["lowerarm_" + s][0], J["hand_" + s][0]; d = (w - e).normalized()
    def f(bm, w=w, d=d, sg=1 if s == "l" else -1):
        near = [v for v in bm.verts if v.co.x * sg > .3]; vs = set(near)
        g = near + [x for x in bm.edges if x.verts[0] in vs and x.verts[1] in vs] + [x for x in bm.faces if all(v in vs for v in x.verts)]
        bmesh.ops.bisect_plane(bm, geom=g, plane_co=w - d * .012, plane_no=d, clear_outer=True)
    edit(jersey, f)
NC0 = Vector((0, J["neck_01"][0].y + .012, 0))
def neckline(a):
    """How far out the neck opening is, by the way it faces: round, a little lower at the front, like any hockey jersey. The band fills the last 3 cm."""
    front = max(0, -math.sin(a)); v = .5 + .5 * math.cos(math.pi * min(1, abs(a + math.pi / 2) / 1.25))
    return 1 / math.hypot(math.cos(a) / .116, math.sin(a) / (.105 - .004 * front)) + .020 * v
jtree = BVHTree.FromObject(jersey, bpy.context.evaluated_depsgraph_get())
def neck_edge():
    """Where the opening really runs, for 180 directions: [how far out, how high]. On a narrow or upright back the full width would land halfway down it, so there it stays closer to the neck."""
    out = []
    for k in range(180):
        a = -math.pi + math.tau * (k + .5) / 180; r = neckline(a); floor = neckz - .085 + .080 * ramp(math.sin(a), -.35, .35)
        for _ in range(22):
            hit = jtree.ray_cast(Vector((math.cos(a) * r, NC0.y + math.sin(a) * r, neckz + .3)), Vector((0, 0, -1)))[0]
            if hit and hit.z > floor: break
            r -= .004
        out.append([r, hit.z if hit and hit.z > floor else floor])
    for _ in range(5): out = [[(out[k - 1][j] + 2 * out[k][j] + out[(k + 1) % 180][j]) / 4 for j in (0, 1)] for k in range(180)]
    return out
EDGE = neck_edge()
def edge_at(co):
    t = (math.atan2(co.y - NC0.y, co.x) + math.pi) / math.tau * 180 - .5; k = math.floor(t); f = t - k; p, q = EDGE[k % 180], EDGE[(k + 1) % 180]
    return p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f
def round_neck(co):                                        # 0 on the edge of the opening, above 0 outside it, measured down the cloth as well
    r, z = edge_at(co); out = math.hypot(co.x, co.y - NC0.y) - r; under = z - co.z - .014
    return math.hypot(max(out, 0), under) if under > 0 else out
def neck_hole(bm):
    kill = [f for f in bm.faces if f.calc_center_median().z > neckz - .20 and round_neck(f.calc_center_median()) < -.002]
    kill += [f for f in bm.faces if f.calc_center_median().z > neckz + .085]; bmesh.ops.delete(bm, geom=list(set(kill)), context="FACES")
edit(jersey, neck_hole)
def collar(bm):
    """Even out the neck opening where it lies on the shoulders and chest, and sew a flat ribbed band inside it."""
    left = {v for v in bm.verts if v.is_boundary and v.co.z > neckz - .22}; loops = []
    while left:
        st = [left.pop()]; lp = list(st)
        while st:
            for e in st.pop().link_edges:
                if e.is_boundary:
                    for w in e.verts:
                        if w in left: left.discard(w); lp.append(w); st.append(w)
        loops.append(lp)
    loops.sort(key=len); ring = loops[-1]
    for lp in loops[:-1]:
        es = [e for e in bm.edges if e.is_boundary and all(v in lp for v in e.verts)]; bmesh.ops.holes_fill(bm, edges=es)
    def lie(a):
        r, z = edge_at(Vector((math.cos(a), NC0.y + math.sin(a), 0))); return Vector((math.cos(a) * r, NC0.y + math.sin(a) * r, z))
    ang = {v: math.atan2(v.co.y - NC0.y, v.co.x) for v in ring}
    for v in ring: v.co = lie(ang[v])
    keep = set(ring); near = {w for v in ring for e in v.link_edges for w in e.verts} - keep
    for _ in range(6): bmesh.ops.smooth_vert(bm, verts=list(near | {w for v in near for e in v.link_edges for w in e.verts} - keep), factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    order = sorted(ring, key=lambda v: ang[v]); z = [v.co.z for v in order]
    for _ in range(4): z = [(z[k - 1] + 2 * z[k] + z[(k + 1) % len(z)]) / 4 for k in range(len(z))]
    for v, q in zip(order, z): v.co.z = q
    print("BUILD collar", len(ring), len(loops), "front %.3f side %.3f back %.3f" % (min(z) - neckz, order[len(z) // 2].co.z - neckz, max(z) - neckz), flush=True)
    es = [e for e in bm.edges if e.is_boundary and all(v in keep for v in e.verts)]
    for inn, up in ((.0100, .0036), (.0100, .0030), (.0070, .0014), (.0018, -.0040), (-.002, -.006)):      # flat on the shoulders, with a rolled edge
        r = bmesh.ops.extrude_edge_only(bm, edges=es); es = [g for g in r["geom"] if isinstance(g, bmesh.types.BMEdge)]
        for v in [g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)]: d = Vector((v.co.x, v.co.y - NC0.y, 0)).normalized(); v.co += -d * inn + Vector((0, 0, up))
cut(jersey, (0, 0, hipz + .02), (0, 0, -1))
biggest(jersey); edit(jersey, collar)
def hem(bm):
    low = min(v.co.z for v in bm.verts); ring = [e for e in bm.edges if e.is_boundary and all(v.co.z < low + .02 for v in e.verts)]
    for k in range(11):
        r = bmesh.ops.extrude_edge_only(bm, edges=ring); vs = [g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)]; ring = [g for g in r["geom"] if isinstance(g, bmesh.types.BMEdge)]
        for v in vs: v.co.z -= .0125; v.co.x *= 1.0055; v.co.y = v.co.y * 1.006
edit(jersey, hem); edit(jersey, lambda bm: bmesh.ops.recalc_face_normals(bm, faces=bm.faces))
def edges(bm):                                       # clean cut edges at cuffs and hems
    for _ in range(6): bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if v.is_boundary and v.co.z < neckz - .24], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
edit(jersey, edges); smooth(jersey); jersey.data.update(); log("jersey", len(jersey.data.vertices))
under = pads.copy(); under.data = pads.data.copy(); bpy.context.scene.collection.objects.link(under)
puff(under, lambda co, n: .030 * bulk * ramp(hipz + .12 - co.z, 0, .1) * ramp(co.z, .55, .7)); remesh(under, .016, 3)
start = [(v.co.copy(), v.normal.copy()) for v in jersey.data.vertices]
cloth(jersey, under, lambda co: ramp(.012 - round_neck(co), 0, .012) if co.z > neckz - .20 else 0, 34, bend=.12, tension=9)
def j0(i): c, n = start[i]; return (c.x, c.z)
def j1(i):
    c, n = start[i]; t, d = arm_t(c); inner = abs(c.x) < J["upperarm_l"][0].x + .02 or d > .125
    if c.z > neckz - .20 and round_neck(c) < .06: return (max(-1.0, min(0.0, -.5 + 9 * (round_neck(c) + .001))), 1.0 if n.y > 0 else 0.0)     # the band: its edge is at -0.5, and the fade is wider than a triangle so it stays smooth
    return (0.0 if inner else t, 1.0 if n.y > 0 else 0.0)
untangle(jersey, under, .003, [v.index for v in jersey.data.vertices if round_neck(start[v.index][0]) < .004 and start[v.index][0].z > neckz - .20]); log("jersey draped")

# --- gloves: the hands, thicker, with a flared cuff
def near_hand(co, back=.035):
    s = "l" if co.x > 0 else "r"; e, w = J["lowerarm_" + s][0], J["hand_" + s][0]; return (co - w).dot((w - e).normalized()) > -back and abs(co.x) > .3
gloves = body.copy(); gloves.data = body.data.copy(); gloves.name = "Gloves"; bpy.context.scene.collection.objects.link(gloves)
edit(gloves, lambda bm: bmesh.ops.delete(bm, geom=[v for v in bm.verts if not near_hand(v.co, .075)], context="VERTS"))
def gl(co, n):
    s = "l" if co.x > 0 else "r"; e, w = J["lowerarm_" + s][0], J["hand_" + s][0]; t = (co - w).dot((w - e).normalized())
    k = J["middle_01_" + s][0]; up = max(0, n.dot(Vector((.6 * (1 if s == "l" else -1), -.1, .8)).normalized()))
    if t < 0: rolls = 0
    elif t < .084: rolls = .0055 + .0065 * abs(math.sin(math.pi * t / .028)) ** .6                 # three padded rolls over the back of the hand
    else: rolls = .0025 + .0030 * abs(math.sin(math.pi * (t - .084) / .024)) ** .6                 # and smaller ones down the fingers
    return .0062 + .019 * ramp(-t, .0, .05) + rolls * up ** .7
if kind == "g":                                      # a goalie's are much thicker, with a wide cuff over the sleeve (playtest, R46: "not skintight")
    CUFF = .135
    gloves.data = body.data.copy(); edit(gloves, lambda bm: bmesh.ops.delete(bm, geom=[v for v in bm.verts if not near_hand(v.co, CUFF)], context="VERTS")); mod(gloves, "SUBSURF", levels=1)
    BACK = {s: Vector((.6 * (1 if s == "l" else -1), -.1, .8)).normalized() for s in "lr"}
    def hand_t(co): s = "l" if co.x > 0 else "r"; e, w = J["lowerarm_" + s][0], J["hand_" + s][0]; ax = (w - e).normalized(); return s, w, ax, (co - w).dot(ax)
    def gl(co, n):
        s, w, ax, t = hand_t(co); up = max(0, n.dot(BACK[s])) ** .6
        bump = abs(math.sin(math.pi * t / .030)) ** .5 if t < .090 else abs(math.sin(math.pi * (t - .090) / .026)) ** .5
        return .0075 + (.004 + .015 * bump if t < .090 else .002 + .009 * bump) * up * ramp(t, -.02, .01) + .006 * ramp(-t, -.02, .02)
    puff(gloves, gl)
    for v in gloves.data.vertices:                   # the wrist is padded all round, and the cuff opens like a bell
        s, w, ax, t = hand_t(v.co)
        if t > .012: continue
        foot = w + ax * t; r = v.co - foot; want = .047 + .020 * ramp(-t, .0, .045) + .014 * ramp(-t, .045, CUFF) + .004 * abs(math.sin(math.pi * (t + .012) / .041)) ** .5; k = ramp(.012 - t, 0, .035)
        v.co = foot + r.normalized() * (r.length * (1 - k) + max(r.length, want) * k)
    def lip(bm):                                     # its edge is thick, and folds back in
        for d, back in ((.010, .002), (.004, .030)):
            es = [e for e in bm.edges if e.is_boundary]; vs = [g for g in bmesh.ops.extrude_edge_only(bm, edges=es)["geom"] if isinstance(g, bmesh.types.BMVert)]
            for v in vs: s, w, ax, t = hand_t(v.co); foot = w + ax * t; v.co += (foot - v.co).normalized() * d + ax * back
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    edit(gloves, lip)
else: puff(gloves, gl)
smooth(gloves)
def glcol(co, n):
    s = "l" if co.x > 0 else "r"; e, w = J["lowerarm_" + s][0], J["hand_" + s][0]; t = (co - w).dot((w - e).normalized())
    back = n.dot(Vector((.6 * (1 if s == "l" else -1), -.1, .8)).normalized())
    if t < -.05: return (1, 0, 0)                               # red = team trim, black = dark, blue = palm
    return (1, 0, 0) if back > .45 and .029 < t < .083 else ((0, 0, 1) if back < -.35 else (0, 0, 0))
def glcol_g(co, n):
    s, w, ax, t = hand_t(co); r = co - w - ax * t; b = r.normalized().dot(BACK[s])
    soft = lambda d: max(0, min(1, .5 + d / .016))                # fades over a few points: the shader makes a clean edge of it
    cuff = min(soft(t + .120), soft(-.038 - t), soft((b + .45) * .05))      # team colour with dark edging, dark on the inside of the arm
    roll = min(soft(t - .030), soft(.060 - t), soft((b - .30) * .05))       # and one roll over the back of the hand
    return (max(cuff, roll), 0, soft((-.35 - n.dot(BACK[s])) * .05) if t > 0 else 0)
paint(gloves, glcol_g if kind == "g" else glcol)

# --- shoes, after four real broomball shoes (see research/RESEARCH.md). Colours: black = upper, red = trim, green = laces (some of it = grey panels), blue = toe cap and the black side of the sole, white = the tread
SHOES = {   # boot height, sole: (height off the ice, how far it sticks out) from the bottom up, ribs round the side (how many, how deep, how slanted)
 "gripper": (.172, ((0, .001), (.004, .005), (.013, .0065), (.0145, .004), (.017, .0075), (.026, .008), (.035, .0075), (.042, .006), (.047, .002), (.049, -.008)), (44, .0021, 2.3)),
 "flatfoot": (.166, ((0, .003), (.003, .006), (.013, .0065), (.0145, .0035), (.017, .008), (.025, .008), (.034, .007), (.042, .003), (.045, -.008)), (52, .0014, 1.2)),
 "hightop": (.215, ((0, .002), (.004, .006), (.013, .0075), (.0145, .0045), (.017, .0085), (.027, .009), (.036, .0085), (.044, .007), (.050, .002), (.052, -.008)), (60, .0022, 0)),
 "featherlight": (.150, ((0, .000), (.004, .004), (.013, .0055), (.0145, .003), (.017, .0065), (.025, .007), (.032, .006), (.038, .004), (.042, .001), (.044, -.008)), (44, .0019, 2.3))}
base_boot = body.copy(); base_boot.data = body.data.copy(); base_boot.name = "boot"; bpy.context.scene.collection.objects.link(base_boot)
edit(base_boot, lambda bm: bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > .26], context="VERTS"))
edit(base_boot, lambda bm: bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary]))
toe0, heel0 = min(v.co.y for v in base_boot.data.vertices), max(v.co.y for v in base_boot.data.vertices)
def upper(co, n): u = (co.y - toe0) / (heel0 - toe0); return .012 + .006 * ramp(co.z, .03, .0) + .008 * ramp(co.z, .11, .15) + .009 * ramp(.30 - u, 0, .18) * ramp(co.z, .015, .04) + .004 * ramp(u, .82, .95)      # a roomy toe, and a padded collar
puff(base_boot, upper)
for v in base_boot.data.vertices:                    # the foot stands on top of a thick sole, with a rounded toe box
    u = (v.co.y - toe0) / (heel0 - toe0); v.co.z += (.016 + .016 * ramp(.42 - u, 0, .22) * ramp(u, -.06, .06)) * ramp(v.co.z, .012, .045) * ramp(.17 - v.co.z, 0, .08)
remesh(base_boot, .0056, 14); cut(base_boot, (0, 0, .004), (0, 0, -1), True)
toe, heel = min(v.co.y for v in base_boot.data.vertices), max(v.co.y for v in base_boot.data.vertices); LEN = heel - toe; mids = {s: sum(v.co.x for v in base_boot.data.vertices if v.co.x * s > 0) / max(1, sum(1 for v in base_boot.data.vertices if v.co.x * s > 0)) for s in (1, -1)}
print("BUILD boot", round(LEN, 3), {k: round(v, 3) for k, v in mids.items()}, flush=True)
UP, TRIM, LACE, CAP, GREY = (0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0, .38, 0)
def boot_colour(kind):
    def f(co, n):
        t = (co.y - toe) / LEN; z = co.z; mid = abs(co.x - mids[1 if co.x > 0 else -1]); far = lambda u, h: math.hypot((t - u) * LEN, z - h); flank = abs(n.x) > .35
        tongue = .25 < t < .52 and mid < .020 and n.z > .1
        if kind == "gripper":                        # canvas, a shiny toe cap with piping, a round badge at the ankle
            if t < .215: return CAP
            if t < .250 or z > .163 or (flank and .0125 < far(.68, .104) < .019): return TRIM
            return UP
        if kind == "flatfoot":                       # a grey panel on the side with a round badge, the heel wrapped in black
            if t < .23: return CAP
            if flank and far(.57, .100) < .0195: return TRIM if far(.57, .100) > .0125 or abs(z - .100) < .003 else CAP
            if flank and .36 + (z - .05) * .9 < t < .74 - (z - .05) * .7 and z < .128: return GREY
            return TRIM if t > .93 and .10 < z < .150 else UP
        if kind == "hightop":                        # tall, grey swooping panels edged in the trim colour
            if t < .24 and z < .10: return CAP
            for u, h, r in ((.36, .120, .052), (.56, .145, .058), (.80, .175, .062)):
                d = far(u, h)
                if flank and r - .0075 < d < r and z < h: return TRIM
                if flank and r <= d < r + .014 and z < h: return GREY
            return TRIM if t > .90 and z > .165 else (GREY if t > .80 and z < .10 else UP)
        if z > .124: return CAP                      # low: a sock above it
        if t < .21: return CAP
        if flank and .285 < t - (z - .05) * .55 < .345: return TRIM                                   # a bright strap in front of a dotted panel
        if flank and .37 < t - (z - .05) * .35 < .66 and .056 < z < .108: return TRIM if math.sin(co.y * 640) > -.1 and math.sin(z * 640) > -.1 else UP
        return TRIM if t > .955 and z < .115 else UP
    def soft(co, n):                                 # edges blend over a few millimetres, or they follow the mesh in steps
        got = [f(co + Vector((0, a * .003, b * .003)), n) for a, b in ((0, 0), (0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (.7, .7), (-.7, .7), (.7, -.7), (-.7, -.7))]; return tuple(sum(c[i] for c in got) / len(got) for i in range(3))
    return soft
from mathutils.bvhtree import BVHTree
def laces(boot, model):                              # real ones: bars across the tongue, and a bow
    tr = BVHTree.FromObject(boot, bpy.context.evaluated_depsgraph_get()); out = []
    def on(x, y, up=.0022):
        h = tr.ray_cast(Vector((x, y, .40)), Vector((0, 0, -1))); return h[0] + h[1] * up if h[0] else None
    for s in (1, -1):
        cx = [v.co.x for v in boot.data.vertices if v.co.x * s > 0 and .28 < (v.co.y - toe) / LEN < .45 and v.co.z > .06]; cx = (min(cx) + max(cx)) / 2; rows = 6 if model != "featherlight" else 5
        for k in range(rows):
            y = toe + LEN * (.275 + .043 * k); w = .019 + .001 * k
            for sl in (.0045, -.0045):
                p = [on(cx + w * (2 * i / 6 - 1), y + sl * (2 * i / 6 - 1)) for i in range(7)]
                if all(p) and max(q.z for q in p) - min(q.z for q in p) < .05: out.append(tube(p, .0019, 6))
    return out
shoe_list = []
for model, (tall, layers, (ridges, deep, slant)) in SHOES.items():
    boot = base_boot.copy(); boot.data = base_boot.data.copy(); boot.name = "Shoes_" + model; bpy.context.scene.collection.objects.link(boot)
    if model == "featherlight": puff(boot, lambda co, n: -.002 - .008 * ramp(co.z, .120, .127))
    if model == "hightop": puff(boot, lambda co, n: .003 + .003 * ramp(co.z, .15, .19))
    if model == "gripper": puff(boot, lambda co, n: .003 * ramp(.225 - (co.y - toe) / LEN, 0, .012))
    soles = []; NS = ridges * 5
    for s in (1, -1):
        pts = [v.co for v in boot.data.vertices if v.co.x * s > 0 and v.co.z < .05]; c = sum(pts, Vector()) / len(pts); prof = []
        for k in range(NS):
            a = math.tau * k / NS; d = Vector((math.cos(a), math.sin(a), 0)); prof.append(max(((p - c).xy.length for p in pts if (p - c).xy.normalized().dot(d.xy) > .985), default=.04))
        for _ in range(NS // 14): prof = [(prof[k - 1] + prof[k] * 2 + prof[(k + 1) % NS]) / 4 for k in range(NS)]
        length = [0.0]                               # ribs evenly spaced along the edge, not by angle
        for k in range(NS): a, b = math.tau * k / NS, math.tau * (k + 1) / NS; length.append(length[-1] + math.hypot(math.cos(b) * prof[(k + 1) % NS] - math.cos(a) * prof[k], math.sin(b) * prof[(k + 1) % NS] - math.sin(a) * prof[k]))
        ang = []; k = 0
        for q in range(NS):
            want = length[-1] * q / NS
            while length[k + 1] < want: k += 1
            ang.append(math.tau * (k + (want - length[k]) / max(1e-9, length[k + 1] - length[k])) / NS)
        def rad_at(a): x = a / math.tau * NS; k0 = int(x) % NS; return prof[k0] + (prof[(k0 + 1) % NS] - prof[k0]) * (x - int(x))
        for v in boot.data.vertices:                 # the upper fills the sole right out to its edge, and rounds over from there, or it's a pointed foot on a raft
            if v.co.x * s <= 0 or v.co.z > .11: continue
            d = v.co - c; r = math.hypot(d.x, d.y); full = rad_at(math.atan2(d.y, d.x) % math.tau); u = (v.co.y - toe) / LEN
            if r < 1e-4 or r >= full: continue
            r2 = r + (full - r) * .92 * ramp(r / full, .50, .82) * ramp((.105 if u < .4 else .092) - v.co.z, 0, .042); v.co.x = c.x + d.x * r2 / r; v.co.y = c.y + d.y * r2 / r
        me = bpy.data.meshes.new("sole"); vs = []; fs = []; top_z = layers[-1][0]
        for li, (z, g) in enumerate(layers):
            for q, a in enumerate(ang):
                rib = math.sin(math.tau * q / 5 + slant * (1 - abs(z / top_z * 2 - 1)) * 2); r = rad_at(a) + g + (deep * max(-1, min(1, rib * 1.8)) if 1 <= li <= len(layers) - 3 else 0); vs.append((c.x + math.cos(a) * r, c.y + math.sin(a) * r, z))
        L = len(layers)
        for r in range(L - 1):
            for k in range(NS): fs.append((r * NS + k, r * NS + (k + 1) % NS, r * NS + NS + (k + 1) % NS, r * NS + NS + k))
        fs += [tuple(reversed(range(NS))), tuple(range((L - 1) * NS, L * NS))]; me.from_pydata(vs, [], fs); soles.append(link(me, "sole"))
    remesh(boot, .0050, 2); cut(boot, (0, 0, .004), (0, 0, -1), True); cut(boot, (0, 0, tall), (0, 0, 1))      # even again after the pulling, or the colours get ragged edges
    paint(boot, boot_colour(model)); strings = laces(boot, model)
    for o in strings: paint(o, lambda co, n: LACE)
    for o in soles: paint(o, lambda co, n: (1, 1, 1) if co.z < .0138 else CAP); active(o); bpy.ops.object.shade_smooth_by_angle(angle=.7)
    smooth(boot); shoe = join([boot] + soles + strings, "Shoes_" + model); shoe.vertex_groups.clear(); shoe_list.append(shoe); log("shoes", model, len(shoe.data.vertices), "laces", len(strings))
bpy.data.objects.remove(base_boot)

# --- head and neck
head = body.copy(); head.data = body.data.copy(); head.name = "Head"; bpy.context.scene.collection.objects.link(head)
edit(head, lambda bm: bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < neckz - .135 or abs(v.co.x) > .122], context="VERTS")); biggest(head); puff(head, lambda co, n: -.007 * ramp(math.hypot(co.x, co.y - NC0.y), .085, .115) * ramp(neckz + .02 - co.z, 0, .05)); smooth(head)
hc = J["head"][0]; hb = [v.co for v in head.data.vertices if v.co.z > hc.z + .02]
lo = Vector([min(c[i] for c in hb) for i in range(3)]); hi = Vector([max(c[i] for c in hb) for i in range(3)]); H0 = hi.z
eyes_src = human_part(base, "joint-l-eye", "tmpe"); eyez = sum(v.co.z for v in eyes_src.data.vertices) / len(eyes_src.data.vertices); bpy.data.objects.remove(eyes_src)
lo.z = eyez - (H0 - eyez) * 1.0; lo.y = min(v.co.y for v in head.data.vertices if v.co.z > lo.z); mid = (lo + hi) / 2
log("head box", [round(x, 3) for x in lo], [round(x, 3) for x in hi], "eye", round(eyez, 3))

# --- helmet: a smooth shell off the head, cut round the face and ears, with raised panels and vents
helmet = head.copy(); helmet.data = head.data.copy(); helmet.name = "Helmet"; bpy.context.scene.collection.objects.link(helmet)
cut(helmet, (0, 0, lo.z + .02), (0, 0, -1), True); puff(helmet, lambda co, n: .004); remesh(helmet, .012, 30, .6)
hcen = Vector((0, mid.y + .004, eyez + .035))
rad = Vector(((hi.x - lo.x) / 2 + .019, (hi.y - lo.y) / 2 + .017, H0 - hcen.z + .021))
me = bpy.data.meshes.new("shell"); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1); bm.to_mesh(me); bm.free()
bpy.data.objects.remove(helmet); helmet = link(me, "Helmet")
def seam_y(d): return .10 + .20 * max(0, .75 - d.z)                                               # where the front half overlaps the back half, slanting down behind the ear
def slot(d, x, a, b, half=.030):
    """How far inside a long rounded vent."""
    y = max(a, min(b, d.y)); return half - math.hypot(abs(d.x) - x - .05 * (1 - d.z), d.y - y)
SLOTS = ((.215, -.56, -.20), (.215, .30, .62), (.46, -.40, -.06), (.46, .30, .52))
def vent_in(d): return max(slot(d, *q) for q in SLOTS) if d.z > .25 else -1
def shell(d):
    """Distance scale and panel height for a direction on the helmet: a two-piece shell, front over back, with ribs, sunk vents and a brow."""
    sq = (abs(d.x) ** 2.7 + abs(d.y) ** 2.7 + abs(d.z) ** 2.7) ** (-1 / 2.7); r = .40 + .60 * sq
    ax = abs(d.x); h = .0045 * ramp(seam_y(d) - d.y, -.012, .012)                                  # the front half lies over the back
    h += .0065 * ramp(.150 - ax, -.012, .022) * ramp(d.z, .30, .50)                               # the middle rib
    h += .0050 * ramp(ax - .305 - .05 * (1 - d.z), -.014, .014) * ramp(.40 - ax, -.016, .010) * ramp(d.z, .34, .50)      # one on either side, past the vents
    h += .0060 * ramp(d.z - (.10 + .16 * ramp(d.y, -.6, .5)), -.10, -.02) * ramp((.33 + .12 * ramp(d.y, -.5, .5)) - d.z, -.012, .018) * ramp(ax, .50, .62)      # the panel over the ears
    h += .0045 * ramp(.055 - d.z, -.02, .02) * ramp(-.30 - d.y, 0, .25)                            # the brow
    h -= .0075 * ramp(vent_in(d), -.004, .010)
    return r, h
for v in me.vertices:
    d = v.co.normalized(); r, h = shell(d); v.co = hcen + Vector((d.x * rad.x, d.y * rad.y, d.z * rad.z)) * r + d * h
def trim_shell(bm):
    kill = []
    for f in bm.faces:
        c = f.calc_center_median() - hcen; y = c.y / rad.y; z = c.z
        low = -.012 if y < -.55 else (-.012 - .055 * ramp(y, -.55, -.25) if y < .3 else -.067 - .03 * ramp(y, .3, .8))
        if z < low: kill.append(f)
        elif abs(c.x) > .04 and ((y + .02) / .30) ** 2 + ((z + .058) / .034) ** 2 < 1: kill.append(f)       # ear hole
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    for _ in range(3):
        b = [v for v in bm.verts if v.is_boundary]
        bmesh.ops.smooth_vert(bm, verts=b, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
edit(helmet, trim_shell); biggest(helmet)
mod(helmet, "SOLIDIFY", thickness=.011, offset=-1); smooth(helmet)
def way(co): d = co - hcen; return Vector((d.x / rad.x, d.y / rad.y, d.z / rad.z))
inside = {v.index for v in helmet.data.vertices if v.normal.dot(v.co - hcen) < 0}
uvs(helmet, "UVMap", lambda i: way(helmet.data.vertices[i].co).normalized()[:2]); uvs(helmet, "UV2", lambda i: (way(helmet.data.vertices[i].co).normalized().z, 1.0 if i in inside else 0.0))      # vents, seam and screws are drawn by view/shaders/helmet.gdshader
# --- cage: curved wires, a frame, chin cup, strap
fy = lo.y - .042; chin = lo.z + .012; wide = rad.x - .004; brow = hcen.z + .004
def cage_pt(a, z):
    k = (z - (brow + chin) / 2) / ((brow - chin) / 2); bul = 1 - .16 * k * k - (.06 if k < -.5 else 0) * (-k - .5) * 2
    return Vector((math.sin(a) * wide * (1.0 if k > -.2 else 1.0 - .24 * (-k - .2)), mid.y - .02 - math.cos(a) * (mid.y - .02 - fy) * bul, z))
wires = []
A = 1.45
for k in range(8): z = chin + (brow - chin) * (k / 7); wires.append(tube([cage_pt(-A + 2 * A * i / 20, z) for i in range(21)], .0028 if 0 < k < 7 else .0042, 8))
for a in (-1.42, -.98, -.6, -.2, .2, .6, .98, 1.42): wires.append(tube([cage_pt(a, chin + (brow - chin) * i / 10) for i in range(11)], .0024 if abs(a) < 1.4 else .0042, 8))
for s in (1, -1): wires.append(tube([cage_pt(s * A, brow - .01), Vector((s * (rad.x + .002), hcen.y + .02, hcen.z + .02))], .004, 8))
cage = join(wires, "Cage"); smooth(cage); paint(cage, lambda co, n: (1, 1, 1))
cup = []
bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1); o = bpy.context.active_object; o.scale = (.03, .017, .02); o.location = (0, lo.y - .002, lo.z + .022); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); cup.append(o)
for s in (1, -1): cup.append(tube([Vector((s * (rad.x - .006), hcen.y + .005, hcen.z - .04)), Vector((s * (rad.x - .012), hcen.y - .02, lo.z + .045)), Vector((s * .045, lo.y + .03, lo.z + .004)), Vector((s * .02, lo.y + .005, lo.z + .012))], .0045, 8))
strap = join(cup, "Strap"); smooth(strap); paint(strap, lambda co, n: (.08, .08, .09))
# without a cage: a plain strap that lies against the jaw and passes under the chin
from mathutils.bvhtree import BVHTree
tree = BVHTree.FromObject(head, bpy.context.evaluated_depsgraph_get()); C0 = Vector((0, hcen.y - .02, hcen.z - .045)); down = (Vector((0, lo.y + .036, lo.z)) - C0).normalized(); loop = []
for i in range(33):
    t = math.pi * i / 32; d = Vector((math.cos(t), 0, 0)) + down * math.sin(t); d.normalize(); hit = tree.ray_cast(C0 + d * .25, -d); reach = (hit[0] - C0).length if hit[0] else .09
    loop.append(reach)
for _ in range(4): loop = [loop[0]] + [(loop[i - 1] + 2 * loop[i] + loop[i + 1]) / 4 for i in range(1, 32)] + [loop[32]]
pts = [C0 + (Vector((math.cos(math.pi * i / 32), 0, 0)) + down * math.sin(math.pi * i / 32)).normalized() * (loop[i] + .003) for i in range(33)]
chinstrap = tube([Vector((rad.x - .004, hcen.y - .004, hcen.z - .012))] + pts + [Vector((-rad.x + .004, hcen.y - .004, hcen.z - .012))], .0042, 8); chinstrap.name = "ChinStrap"; smooth(chinstrap); paint(chinstrap, lambda co, n: (.08, .08, .09))
def lens(name, rows, step, A):                          # clear plastic hung from the helmet's brow. Red = the edge trim
    me = bpy.data.meshes.new(name); vs = []; fs = []; NC = 41
    for r in range(rows):
        k = r / (rows - 1)
        for i in range(NC):
            a = -A + 2 * A * i / (NC - 1); f = abs(a) / A; fy_ = mid.y - .02 - (hcen.y - rad.y - .014 - .010 * math.sin(math.pi * min(1, k * 1.05)))
            drop = k * step * (1 - .34 * f ** 3.5)                                              # shorter toward the ears
            vs.append((math.sin(a) * (rad.x + .006 - .012 * k * k * (step > .1)), mid.y - .02 - math.cos(a) * fy_, hcen.z + .012 - drop))
    for r in range(rows - 1):
        for i in range(NC - 1): fs.append((r * NC + i, r * NC + i + 1, r * NC + NC + 1 + i, r * NC + NC + i))
    me.from_pydata(vs, [], fs); o = link(me, name); smooth(o); bottom = {i for i in range(len(vs)) if i >= (rows - 1) * NC or i % NC in (0, NC - 1)}
    edge = [vs[i] for i in range(0, rows * NC, NC)] + [vs[i] for i in range((rows - 1) * NC, rows * NC)] + [vs[i] for i in range(rows * NC - 1, 0, -NC)]
    return o, tube([Vector(p) for p in edge], .0011, 6)
(visor, rim1), (shield, rim2) = lens("Visor", 10, .080, 1.30), lens("Shield", 18, hcen.z + .012 - lo.z + .004, 1.36)
clips = [tube([Vector((s * (rad.x + .004), hcen.y - .045, hcen.z + .022)), Vector((s * (rad.x + .004), hcen.y - .085, hcen.z + .016))], .0045, 8) for s in (1, -1)]
rim1.name = "VisorRim"; rim2.name = "ShieldRim"; rim1 = join([rim1] + clips, "VisorRim")
for o in (visor, shield, rim1, rim2): paint(o, lambda co, n: (1, 1, 1)); smooth(o)
log("helmet", len(helmet.data.vertices), "cage", len(cage.data.vertices))

# --- the goalie wears a mask instead: a shell over the forehead, ears and jaw, its own plate at the back held by straps, and a cage that stands out in front. Colours: view/shaders/mask.gdshader
if kind == "g":
    for o in (helmet, cage, strap): bpy.data.objects.remove(o)
    C = Vector((0, mid.y, eyez)); MX, MF, MB, MT, ML = (hi.x - lo.x) / 2 + .019, (hi.y - lo.y) / 2 + .034, (hi.y - lo.y) / 2 + .020, H0 - eyez + .020, eyez - lo.z + .066      # half as wide, front, back, up, down
    def seam_at(z): return .022 + .36 * z                                                              # where the front ends: far back on top, forward at the jaw
    def mask_at(d, over=0.0):
        sq = (abs(d.x) ** 2.6 + abs(d.y) ** 2.6 + abs(d.z) ** 2.6) ** (-1 / 2.6); r = .46 + .54 * sq; p = Vector((d.x * MX, d.y * (MF if d.y < 0 else MB), d.z * (MT if d.z > 0 else ML))) * r
        p.x *= 1 - .36 * ramp(-p.z, .01, .135) * ramp(-p.y, -.03, .08); p.y -= .014 * ramp(-p.z, .055, .125) * ramp(-p.y, .02, .08)      # the jaw comes in, the chin sticks out
        front = p.y < seam_at(p.z) + .008
        out = .0055 * ramp(.020 + .10 * max(0, p.z - .05) - abs(p.x), -.006, .006) * ramp(p.z, .052, .075) * ramp(-p.y, -.05, .0)      # a ridge over the forehead
        out += .0060 * ramp(p.z, .040, .052) * ramp(.074 - p.z, -.014, .004) * ramp(-p.y, .03, .07)     # the brow
        out += .0050 * ramp(p.y - seam_at(p.z) + .016, -.004, .004) if front else -.0070                # a rolled edge at the back, and the plate sits lower
        return C + p + d * (out + over)
    me = bpy.data.meshes.new("mask"); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1); bm.to_mesh(me); bm.free()
    for v in me.vertices: v.co = mask_at(v.co.normalized())
    helmet = link(me, "Helmet"); bpy.context.view_layer.update()
    face_of = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    OT, OB = .040, -.086                                                                               # the opening, a shield: widest at the cheekbones
    def half_open(z): return .066 + .010 * ramp(OT - z, 0, .030) if z > .010 else .076 - .040 * ((.010 - z) / (.010 - OB)) ** 1.15
    def opening(x, z): m = (OT + OB) / 2; return ((abs(x) / half_open(max(z, OB))) ** 7 + (abs(z - m) / ((OT - OB) / 2)) ** 7) ** (1 / 7)      # below 1: inside it
    def trim_mask(bm):
        kill = []
        for f in bm.faces:
            c = f.calc_center_median() - C; back = c.y - seam_at(c.z); low = -.142 + .052 * ramp(c.y, -.105, .0) if back < 0 else -.052
            if c.z < low or 0 < back < .013 or c.y < -.02 and opening(c.x, c.z) < 1: kill.append(f)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        for _ in range(7): bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if v.is_boundary], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    edit(helmet, trim_mask); mod(helmet, "DECIMATE", ratio=.30); mod(helmet, "SOLIDIFY", thickness=.008, offset=-1); smooth(helmet)
    inside = {v.index for v in helmet.data.vertices if v.normal.dot(v.co - C) < 0}
    uvs(helmet, "UVMap", lambda i: ((helmet.data.vertices[i].co - C) * 5)[:2]); uvs(helmet, "UV2", lambda i: ((helmet.data.vertices[i].co.z - C.z) * 5, 1.0 if i in inside else 0.0))      # where each spot is, in units of 20 cm
    # the throat: a plate hung from the chin on two cords, painted like the rest, and a padded guard round the neck (below, "NeckGuard")
    rim_ = [v.co for v in helmet.data.vertices if abs(v.co.x) < .02 and v.co.y < C.y]; chin = min(rim_, key=lambda c: c.z)
    top_z, top_y = chin.z - .004, chin.y + .012; PW, PH = .066, .088
    def plate_at(u, v): w = PW * (1 - .10 * v - .55 * max(0, v - .45) ** 2.2 / .55 ** 2.2); x = u * w; return Vector((x, top_y + 6.2 * x * x + .020 * v, top_z - PH * v * (1 - .16 * abs(u) ** 3) + .010 * abs(u) ** 2 * (1 - v)))
    NU, NV = 17, 13; pm = bpy.data.meshes.new("plate"); pm.from_pydata([plate_at(-1 + 2 * i / (NU - 1), j / (NV - 1)) for j in range(NV) for i in range(NU)], [], [(j * NU + i, (j + 1) * NU + i, (j + 1) * NU + i + 1, j * NU + i + 1) for j in range(NV - 1) for i in range(NU - 1)])
    plate = link(pm, "plate"); mod(plate, "SOLIDIFY", thickness=.0045, offset=0); mod(plate, "BEVEL", width=.0014, segments=2, limit_method="ANGLE"); smooth(plate)
    behind = {v.index for v in plate.data.vertices if v.normal.y > .3}
    cords = [tube([Vector((s * .036, chin.y + .010, chin.z + .012)), Vector((s * .037, chin.y + .006, chin.z - .003)), plate_at(s * .56, .10) + Vector((0, -.004, 0)), plate_at(s * .56, .14) + Vector((0, .004, 0))], .0024, 6) for s in (1, -1)]
    for o, dark_ in ((plate, behind), *((c, None) for c in cords)):
        uvs(o, "UVMap", lambda i, o=o: ((o.data.vertices[i].co - C) * 5)[:2]); uvs(o, "UV2", lambda i, o=o, d=dark_: ((o.data.vertices[i].co.z - C.z) * 5, 1.0 if d is None or i in d else 0.0))
    throat = [plate] + cords
    guard = head.copy(); guard.data = head.data.copy(); bpy.context.collection.objects.link(guard); guard.name = "NeckGuard"
    def keep_neck(bm):
        kill = [f for f in bm.faces if (lambda c: c.z > chin.z + .046 + .040 * ramp(c.y, C.y - .05, C.y + .06) or c.z < neckz - .07 or math.hypot(c.x, c.y - NC0.y) > .105)(f.calc_center_median())]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        for _ in range(8): bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if v.is_boundary], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    edit(guard, keep_neck); biggest(guard); puff(guard, lambda co, n: .0085 + .0012 * math.sin(co.z * 420)); mod(guard, "SOLIDIFY", thickness=.005, offset=-1); smooth(guard); paint(guard, lambda co, n: (1, 1, 1))
    log("throat", tuple(round(c, 3) for c in chin - C), "guard", len(guard.data.vertices))
    def wire_at(x, z, over=.004):
        hit = face_of.ray_cast(Vector((x, -1, C.z + z)), Vector((0, 1, 0)))[0]; return Vector((x, hit.y - over - .024 * math.sqrt(max(0, 1 - min(1, opening(x, z)) ** 2)), C.z + z))
    def edge_x(z): m = (OT + OB) / 2; return half_open(z) * max(0, 1 - (abs(z - m) / ((OT - OB) / 2)) ** 7) ** (1 / 7)
    ring = []
    for i in range(72):
        a = math.tau * i / 72; ca, sa = math.cos(a), math.sin(a); q = (abs(ca) ** 7 + abs(sa) ** 7) ** (-1 / 7); z = (OT + OB) / 2 + sa * q * (OT - OB) / 2; ring.append(wire_at(ca * q * half_open(z) * 1.03, z, .0045))
    wires = [tube(ring + ring[:1], .0036, 8)]
    def bar(pts, r=.0026, over=.004):                                                                  # a wire through these spots on the front, smoothly
        out = []
        for i in range(len(pts) - 1):
            p0, p1, p2, p3 = [Vector(pts[max(0, min(len(pts) - 1, i + k))]).to_3d() for k in (-1, 0, 1, 2)]
            for k in range(8): t = k / 8; out.append(((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3) / 2)
        out.append(Vector(pts[-1]).to_3d()); wires.append(tube([wire_at(p.x, p.y, over) for p in out], r, 8))
    for z in (-.026, -.047, -.067): x = edge_x(z); bar([(-x, z), (-x / 2, z), (0, z), (x / 2, z), (x, z)])
    for s in (1, -1):
        bar([(s * .009, OT), (s * .0095, .0), (s * .011, -.04), (s * .013, OB)], over=.0068)
        bar([(s * .040, OT), (s * .050, .012), (s * .046, -.010), (s * .030, -.045), (s * .026, OB)], over=.0068)      # round the eye, then in toward the chin
        for z in (.030, -.055): e = s * edge_x(z); wires.append(tube([wire_at(e, z), wire_at(e + s * .013, z, .003)], .0045, 8))      # the clips
    cage = join(wires, "Cage"); smooth(cage); paint(cage, lambda co, n: (1, 1, 1)); bands = []
    def band(way, half):                                                                               # a flat strap over the gap. way: directions from the middle of the head
        vs, fs = [], []; L = len(way)
        for i, d in enumerate(way):
            d = d.normalized(); on = (way[min(i + 1, L - 1)].normalized() - way[max(i - 1, 0)].normalized()); side = d.cross(on).normalized(); c = mask_at(d, .0035)
            buckle = .0025 if i in (3, 4) else 0
            for w, h in ((-1, -.003), (-1, .001 + buckle), (1, .001 + buckle), (1, -.003)): vs.append(c + side * half * (1.12 if buckle else 1) * w + d * h)
        for i in range(L - 1):
            for k in range(3): fs.append((i * 4 + 4 + k, i * 4 + 5 + k, i * 4 + k + 1, i * 4 + k))
        me = bpy.data.meshes.new("band"); me.from_pydata(vs, [], fs); o = link(me, "band"); at = {(way[k].normalized()).freeze() for k in (3, 4)}
        paint(o, lambda co, n: (1, 0, 0) if any((co - C).normalized().dot((mask_at(d) - C).normalized()) > .994 for d in at) else (1, 1, 1)); bands.append(o)
    for s in (1, -1):
        for z, z2 in ((.50, .40), (-.40, -.16)): band([Vector((s, y, z + (z2 - z) * i / 11)) for i, y in enumerate([-.55 + 1.75 * k / 11 for k in range(12)])], .0085)
    band([Vector((0, -.25 + 1.45 * k / 11, 1 - .35 * k / 11)) for k in range(12)], .0085)
    helmet = join([helmet] + throat, "Helmet")
    strap = join(bands, "Strap"); active(strap); bpy.ops.object.shade_smooth_by_angle(angle=.5); log("mask", len(helmet.data.vertices), "cage", len(cage.data.vertices))

bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=18, radius=1); hat = bpy.context.active_object; hat.scale = (rad.x - .004, rad.y + .002, rad.z + .012); hat.location = (0, mid.y + .004, eyez + .03); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
cut(hat, (0, 0, eyez + .012), (0, 0, -1)); hat.name = "Hat"; puff(hat, lambda co, n: .006 * ramp(eyez + .06 - co.z, 0, .004) + .0012 * math.sin(math.atan2(co.y, co.x) * 40)); smooth(hat); paint(hat, lambda co, n: (1, 0, 0) if co.z < eyez + .056 else (1, 1, 1))
# --- eyes and a ponytail (for the women)
worn = faces.assets(base); extra = []; chinz = min(v.co.z for v in head.data.vertices if v.co.y < lo.y + .03)
moves = faces.measure(base, kind, worn, faces.front_of(base, eyez, lo.y, chinz), faces.jaw_of(base, eyez, chinz, neckz)); shapes = []       # [(thing, {shape: moves})], put on right at the end
src = [d.value for d in head.data.attributes["src"].data]; head_moves = {nm: [m[0][i] for i in src] for nm, m in moves.items()}; shapes.append((head, head_moves))
for k, (o, nm) in enumerate(zip(worn, ("Eyes", "Brows", "Lashes", "Teeth"))):
    c = flat(o, nm); c.name = nm; c.modifiers.clear(); c.parent = None; mv = {n: m[1][k] for n, m in moves.items()}
    if nm == "Eyes": balls = faces.eyeballs(c); mv = {**{n: m for n, m in mv.items() if n not in faces.SHAPES}, **faces.look_moves(c)}
    if nm == "Teeth": was = [v.co.copy() for v in c.data.vertices]; bpy.data.objects.remove(c); c, mv = faces.teeth(was, mv, [v.co.copy() for v in head.data.vertices], head_moves, [tuple(p.vertices) for p in head.data.polygons])
    extra.append(c); rigid(c, "head"); smooth(c); shapes.append((c, mv))
def lid_shade(co, n):                                # the lids and lashes keep the top and corners of the eye darker
    c, r = balls[1 if co.x > 0 else -1]; k = 1 - .45 * ramp((co.z - c.z) / r, .12, .6) - .22 * ramp(abs(co.x - c.x) / r, .35, .9) - .15 * ramp((c.z - co.z) / r, .2, .7); k = max(.2, k); return (k, k * .985, k * .97)
paint(extra[0], lid_shade)
ears = [v.co for v in head.data.vertices if abs(v.co.z - eyez) < .06]; earx = max(abs(c.x) for c in ears); ears = [c for c in ears if abs(c.x) > earx - .012]; eary = sum(c.y for c in ears) / len(ears)
def hair_at(co, n):                                  # red = short hair: sideburns, round the ears and down the back
    d = co.y - eary; up = co.z - eyez; ear = abs(co.x) > earx - .017 and -.022 < d < .03 and up < .03
    line = .045 - .078 * ramp(d, -.046, -.034) + .055 * ramp(d, -.024, -.014) - .075 * ramp(d, .014, .030) - .02 * ramp(d, .04, .09)
    return (0 if ear else ramp(up, line - .007, line + .007), 0, 0)
paint(head, hair_at)
if kind == "f":
    tail = tube([Vector((0, hi.y + y, hcen.z + z)) for y, z in ((.0, -.05), (.028, -.055), (.04, -.09), (.042, -.14), (.034, -.19), (.03, -.225))], .02, 10); mod(tail, "SUBSURF", levels=1); tail.name = "Tail"
    for v in tail.data.vertices:
        t = (hcen.z - .05 - v.co.z) / .175; cx = Vector((0, hi.y + .036, v.co.z)); k = 1.25 - 1.0 * max(0, t - .35) if t > .1 else .75
        v.co.x *= max(k, .15)
    smooth(tail); extra.append(tail); rigid(tail, "head"); paint(tail, lambda co, n: (1, 1, 1))

cut(pants, (0, 0, hipz + .005), (0, 0, 1)) if False else None
names = [b for b in BONES if b != "Root"]
FING = [n for n in names if n[:5] in ("index", "middl", "pinky", "ring_", "thumb")]; cloth_src = flat(body, "cloth_src")
for n in FING: move_weights(cloth_src, {n: ("hand_" + n[-1], 1.0)})
for s in "lr": move_weights(cloth_src, {"hand_" + s: ("lowerarm_" + s, 1.0)})
CL = [n for n in names if n not in FING and not n.startswith("hand")]
weights_from(cloth_src, jersey, CL, 4); weights_from(cloth_src, pants, [n for n in CL if n[:5] in ("pelvi", "spine", "thigh", "calf_", "foot_")], 4)
for s in "lr": move_weights(jersey, {"thigh_" + s: ("pelvis", .12), "calf_" + s: ("thigh_" + s, 1.0)})
def span_thighs(o):
    """The front of the hem lies across both thighs, so its middle goes with the two of them. On the hips alone it hangs between the legs like an apron."""
    g = {n: o.vertex_groups.get("thigh_" + n) or o.vertex_groups.new(name="thigh_" + n) for n in "lr"}
    for v in o.data.vertices:
        c = v.co
        if abs(c.x) > .22: continue
        k = .85 * ramp(-c.z, -(hipz + .07), -(hipz - .07)) * ramp(-c.y, -.03, .05)
        if k <= 0: continue
        for w in v.groups: w.weight *= 1 - k
        left = ramp(c.x, -.11, .11)
        g["l"].add([v.index], k * left, "ADD"); g["r"].add([v.index], k * (1 - left), "ADD")
span_thighs(jersey)

if kind == "g":                                      # they came with the hand they're made of. The nearest finger could be the wrong one now they're this thick
    for g in list(gloves.vertex_groups):
        if g.name not in names: gloves.vertex_groups.remove(g)
    active(gloves); bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4); bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
else: weights_from(body, gloves, names, 0)
weights_from(body, head, names, 0); [weights_from(body, o, ["foot_l", "foot_r", "ball_l", "ball_r", "calf_l", "calf_r"], 2) for o in shoe_list]
uvs(jersey, "UVMap", j0); uvs(jersey, "UV2", j1, lambda f: [(u, max(b for _, b in f)) for u, _ in f] if all(u <= 0 for u, _ in f) else f); uvs(pants, "UVMap", lambda i: (pst[i][0].x, pst[i][0].z)); uvs(pants, "UV2", p1, lambda f: [(u + 2 if u < 0 else u, v) for u, v in f] if max(u for u, _ in f) - min(u for u, _ in f) > 1 else f)
for o in (helmet, cage, strap, chinstrap, visor, shield, rim1, rim2, hat): rigid(o, "head")
if kind == "g": weights_from(body, guard, names, 2); mat(guard, "strap", (.03, .03, .03)); extra.append(guard)
smooth(jersey); smooth(pants)
for o, m, c in ((jersey, "jersey", (.7, .05, .05)), (pants, "pants", (.02, .02, .025)), (gloves, "gloves", (.03, .03, .035)), *((o, "shoes", (.05, .05, .05)) for o in shoe_list), (shield, "visor", (.7, .8, .9)), (rim1, "rim", (.03, .03, .03)), (rim2, "rim", (.03, .03, .03)), (helmet, "helmet", (.8, .8, .8)), (cage, "cage", (.6, .6, .62)), (strap, "strap", (.03, .03, .03)), (chinstrap, "strap", (.03, .03, .03)), (visor, "visor", (.7, .8, .9)), (hat, "hat", (.2, .2, .3)), (head, "skin", (.7, .45, .35))): mat(o, m, c)
for o in extra: o.name != "NeckGuard" and mat(o, o.name.lower(), (.2, .12, .07) if o.name != "Eyes" else (.9, .9, .9))
parts = [head, jersey, pants, gloves, *shoe_list, helmet, cage, strap, chinstrap, visor, shield, rim1, rim2, hat] + extra
near = [v.co.copy() for v in head.data.vertices]
for o in [chinstrap, strap] + ([guard] if kind == "g" else []): shapes.append((o, faces.near_moves(o, near, head_moves)))
for o, mv in shapes: faces.add_shapes(o, mv)
for o in parts: bind(o, rig)
rig.name = "Rig"
export([rig] + parts, os.path.join(OUT, "player_%s.glb" % kind))
log("exported", sum(len(o.data.vertices) for o in parts))
if "nopic" not in sys.argv:
    for o in list(bpy.data.objects):
        if o.type in ("MESH", "ARMATURE") and o not in parts: o.hide_render = True
    for o in [visor, shield, rim1, rim2] + shoe_list[1:]: o.hide_render = True
    for nm, c, at, l, res in (("front", (1.5, -3.4, 1.5), (0, 0, .95), 55, (600, 900)), ("back", (-1.4, 3.4, 1.6), (0, 0, .95), 55, (600, 900)), ("face", (.45, -.85, 1.75), (0, -.02, 1.68), 60, (700, 900))): shoot(os.path.join(HERE, "out", "%s_%s.png" % (kind, nm)), c, at, l, res)
    log("pictures")
