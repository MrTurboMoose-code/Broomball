"""Broom, ball, goalie blocker, net frame, whistle: everything that isn't a person or the building."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
clear(); parts = []
# --- broom head (Godot: y up the shaft, z the hitting face). Built in Blender axes: x side, z up the shaft, y the face.
HH, TH = .215, .062
SHAPES = {   # half-width at each height above the bottom edge; holes (x, z, radius, sides); slant of the bottom edge
 "teardrop": ([(0, .047), (.012, .056), (.035, .066), (.06, .0705), (.085, .067), (.11, .056), (.135, .040), (.155, .029), (.18, .0235), (HH, .021)],
   [(0, .066, .0125, 20)] + [(sx * .038, z, .0068, 20) for sx in (1, -1) for z in (.046, .068)] + [(sx * .027, z, .0068, 20) for sx in (1, -1) for z in (.026, .092)], 0),
 "wedge": ([(0, .073), (.008, .0755), (.03, .072), (.06, .0645), (.09, .055), (.12, .0440), (.15, .0330), (.18, .0250), (HH, .021)],
   [(sx * x, z, .0112, 6) for sx in (1, -1) for x, z in ((.034, .046), (.027, .078))], 0),
 "angled": ([(0, .064), (.010, .069), (.035, .070), (.06, .066), (.09, .057), (.12, .0450), (.15, .0325), (.18, .0245), (HH, .021)],
   [(-.036, .062, .0085, 4), (-.012, .056, .0095, 4), (.013, .050, .0095, 4), (.037, .044, .0085, 4), (-.018, .088, .0075, 4), (.012, .083, .0075, 4)], .30)}
def half(PTS, z):       # half-width at height z above the bottom edge: a smooth curve through the points
    for i in range(len(PTS) - 1):
        (a, x), (b, y) = PTS[i], PTS[i + 1]
        if z <= b + 1e-6:
            p = PTS[i - 1] if i else (a - .01, x); q = PTS[i + 2] if i + 2 < len(PTS) else (b + .01, y); t = (z - a) / (b - a); h = b - a
            m0, m1 = (y - p[1]) / (b - p[0]) * h, (q[1] - x) / (q[0] - a) * h
            return (2*t**3 - 3*t*t + 1) * x + (t**3 - 2*t*t + t) * m0 + (3*t*t - 2*t**3) * y + (t**3 - t*t) * m1
    return PTS[-1][1]
def thick(z): return TH / 2 * (1 - .28 * min(1, max(0, (z - .02) / .13))) if z < .15 else .0224
def broom_head(kind):
    PTS, holes, slant = SHAPES[kind]; vs, fs = [], []; NZ, NA = 44, 40
    for i in range(NZ + 1):
        z = HH * i / NZ
        for k in range(NA):
            a = math.tau * k / NA; ca, sa = math.cos(a), math.sin(a); p = 5.0 if z < .11 else 5.0 - 3.0 * min(1, (z - .11) / .06)
            q = (abs(ca) ** p + abs(sa) ** p) ** (-1 / p); x, y = ca * q * half(PTS, z), sa * q * thick(z)
            if abs(sa * q) > .8 and .012 < z < .12: y *= 1 - .16 * max(0, 1 - ((x / .05) ** 2 + ((z - .065) / .055) ** 2))        # dished faces
            vs.append((x, y, z + slant * x * max(0, 1 - z / .13) ** 1.2))
    for i in range(NZ):
        for k in range(NA): fs.append((i * NA + k, i * NA + (k + 1) % NA, (i + 1) * NA + (k + 1) % NA, (i + 1) * NA + k))
    fs += [tuple(reversed(range(NA))), tuple(range(NZ * NA, NZ * NA + NA))]
    me = bpy.data.meshes.new(kind); me.from_pydata(vs, [], fs); hd = link(me, "Head_" + kind)
    for x, z, r, n in holes:
        bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=r, depth=.2, location=(x, 0, z), rotation=(math.pi / 2, 0, 0)); c = bpy.context.active_object; mod(hd, "BOOLEAN", object=c, operation="DIFFERENCE", solver="EXACT"); bpy.data.objects.remove(c)
    mod(hd, "BEVEL", width=.0022, segments=2, limit_method="ANGLE", angle_limit=.7)
    for v in hd.data.vertices: v.co.z -= .12           # the game's centre of the head
    active(hd); bpy.ops.object.shade_smooth_by_angle(angle=.6); mat(hd, "broom_rubber"); return hd
heads = [broom_head(k) for k in SHAPES]; parts += heads; hd = heads[0]
# --- shaft: eight-sided, 1 m long centred on 0 along z, tape at the top and a second grip lower down
tape = lambda z: (-.5 < z < -.23) or (-.02 < z < .13)
def shaft(name, N, R, knob):
    vs, fs, rings = [], [], []
    def ring(z, r): rings.append(len(vs)); [vs.append((math.cos(math.tau * (k + .5) / N) * r, math.sin(math.tau * (k + .5) / N) * r, z)) for k in range(N)]
    ring(-.5, .004); ring(-.5, R + .0023)
    for i in range(101):
        z = -.5 + i / 100; ring(z, R + (.0016 + .0006 * (i % 3 == 0) if tape(z) else 0) + (knob if z < -.482 else 0))
    ring(.5, .004)
    for a, b in zip(rings, rings[1:]):
        for k in range(N): fs.append((a + k, a + (k + 1) % N, b + (k + 1) % N, b + k))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); o = link(me, name); paint(o, lambda co, n: (1, 0, 0) if tape(co.z) else ((0, 1, 0) if .17 < co.z < .34 else (0, 0, 0)))
    active(o); bpy.ops.object.shade_smooth_by_angle(angle=.5); mat(o, "broom_shaft"); uvs(o, "UVMap", lambda i: (math.atan2(o.data.vertices[i].co.y, o.data.vertices[i].co.x) / math.tau + .5, o.data.vertices[i].co.z + .5)); return o
sh = shaft("Shaft_aluminum", 8, .0162, .004); parts += [sh, shaft("Shaft_wood", 20, .0158, 0), shaft("Shaft_carbon", 8, .0150, .006)]
# --- ball
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=.073); ball = bpy.context.active_object; ball.name = "Ball"; smooth(ball); mat(ball, "ball"); parts.append(ball)
# --- the ball after it splits: two ragged shells (white = outside, black = the inside and the torn edge)
for nm, sg in (("BallHalf_a", 1), ("BallHalf_b", -1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=48, radius=.073); o = bpy.context.active_object; o.name = nm
    tear = lambda co: .010 * math.sin(math.atan2(co.y, co.x) * 5 + .7) + .006 * math.sin(math.atan2(co.y, co.x) * 13) + .004 * math.sin(math.atan2(co.y, co.x) * 29)
    def crop(bm):
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if (v.co.z - tear(v.co)) * sg < -.0015], context="VERTS")
        for v in bm.verts:
            if v.is_boundary: v.co.z = tear(v.co) - .0005 * sg
    edit(o, crop); mod(o, "SOLIDIFY", thickness=.007, offset=-1); smooth(o); paint(o, lambda co, n: (1, 1, 1) if co.length > .0715 else (0, 0, 0)); mat(o, "ball"); parts.append(o)
# --- goalie's blocker, like the real ones (playtest, R46): a thick board that curves away at the top, quilted panels, dark edging, a side plate for the fingers and padding between the board and the hand. Book: at most 21.6 x 41.9 cm. Godot: x out of the hand, y up the arm, z wide
def ramp(x, a, b): x = max(0, min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x)
def slab(size, at, corner, edge):
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.active_object; o.scale = size; bpy.ops.object.transform_apply(scale=True)
    edit(o, lambda bm: bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().x) > .9], offset=corner, segments=6, affect="EDGES", profile=.5))
    mod(o, "BEVEL", width=edge, segments=4, limit_method="ANGLE"); o.location = at; bpy.ops.object.transform_apply(location=True); return o
bl = join([slab((.046, .210, .412), (0, 0, 0), .034, .013), slab((.085, .018, .190), (-.045, .094, -.015), .006, .006), slab((.055, .110, .200), (-.040, -.005, -.02), .020, .018)], "Blocker")
remesh(bl, .0042, 3); was = [v.co.copy() for v in bl.data.vertices]
def inset(c):               # how far in from the edge of the board, corners rounded
    y, z = max(abs(c.y) - .071, 0), max(abs(c.z) - .172, 0); return .034 - math.hypot(y, z) if y or z else min(.105 - abs(c.y), .206 - abs(c.z))
def slant(c): return c.z + .30 * c.y          # the panels run slantwise
SEAMS = (-.120, -.062, .062, .120)
for v, c in zip(bl.data.vertices, was):
    if c.x > .012:
        near = min([abs(inset(c) - .019)] + [abs(slant(c) - s) for s in SEAMS if inset(c) > .019])
        v.co.x += .006 * min(1, near / .010) - .006 if inset(c) > .010 else 0
        v.co.x += .004 * ramp(inset(c), .019, .06)
    v.co.x += .042 * ramp(c.z, .02, .36) * 2 * .8 + .010 * (min(c.z, 0) / .2) ** 2
def blcol(i):
    c = was[i]
    soft = lambda d: max(0, min(1, .5 + d / .014))      # fades over a few points: the shader makes a clean edge of it
    w = soft(inset(c) - .019) if c.x > .010 else 0; r = w * (1 - soft(min(abs(slant(c)) - .062, .120 - abs(slant(c)))))
    return (w, r, r)
at_ = iter(range(len(was))); smooth(bl); paint(bl, lambda co, n: blcol(next(at_))); mat(bl, "blocker"); parts.append(bl); print("BUILD blocker", len(was), flush=True)
# --- net frame for one end; x out from the goal line (positive = into the net), Blender y across, z up. Sizes match sim/rink.gd
W, TP, D, DT, R = 1.05 + .032, 1.5 + .032, 1.0, .75, .032      # a plain box like the real ones (playtest's photos, R46): the back leans in a little, a post in each corner, nothing in the middle
def bend(pts, r=.12, n=8):
    out = [Vector(pts[0])]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        a, b, c = map(Vector, (a, b, c)); p = b + (a - b).normalized() * r; q = b + (c - b).normalized() * r
        for i in range(n + 1): t = i / n; out.append(p * (1 - t) ** 2 + b * 2 * t * (1 - t) + q * t * t)
    return out + [Vector(pts[-1])]
fr = [tube(bend([(0, -W, 0), (0, -W, TP), (0, W, TP), (0, W, 0)], .09), R, 16)]
fr.append(tube(bend([(0, -W, .03), (D, -W, .03), (D, W, .03), (0, W, .03)], .07), .028, 12))
fr.append(tube(bend([(0, -W, TP), (DT, -W, TP), (DT, W, TP), (0, W, TP)], .07), .026, 12))
for sg in (-1, 1): fr.append(tube([Vector((D - .02, sg * (W - .015), .03)), Vector((DT - .02, sg * (W - .015), TP))], .026, 12))
frame = join(fr, "NetFrame"); smooth(frame); mat(frame, "net_paint", (.75, .03, .03), .35); parts.append(frame)
# netting: flat sheets with uvs in metres (the string pattern is drawn by a shader)
def sheet(name, f, nu, nv):
    vs, fs, uv = [], [], []
    for i in range(nu + 1):
        for j in range(nv + 1): p, t = f(i / nu, j / nv); vs.append(p); uv.append(t)
    for i in range(nu):
        for j in range(nv): a = i * (nv + 1) + j; fs.append((a, a + 1, a + nv + 2, a + nv + 1))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); o = link(me, name); uvs(o, "UVMap", lambda i: uv[i]); smooth(o); return o
def wall(u, v):         # from post to post round the back: a third of the way is each side, the corners are sharp. Same as _hang() in view/netting.gd
    s = u * 2 - 1; a = abs(s); sg = 1 if s > 0 else -1; deep = D + (DT - D) * v
    if a > 2 / 3: x, y, along = deep * (1 - a) * 3, sg * W, W + D * (a - 2 / 3) * 3
    else: x, y, along = deep + .04 * math.sin(math.pi * v) * (1 - (a * 1.5) ** 4), sg * W * a * 1.5, W * a * 1.5
    return (x, y, v * (TP - .01)), (sg * along, v * TP)
def roof(u, v): y = (u * 2 - 1) * W; return (v * DT, y, TP - .015 - .05 * math.sin(math.pi * v) * math.sin(math.pi * u)), (y, v * DT)
net = join([sheet("wall", wall, 48, 16), sheet("roof", roof, 24, 8)], "Netting"); mat(net, "netting", (.95, .95, .95)); net.vertex_groups.clear(); parts.append(net)
export(parts, os.path.join(OUT, "gear.glb"))
for o in parts: o.hide_render = True
for o in heads + [ball, bl, bpy.data.objects["BallHalf_a"], bpy.data.objects["BallHalf_b"]]: o.hide_render = False
heads[1].location.x = -.2; heads[2].location.x = -.4; ball.location = (.2, 0, -.05); bl.location = (.42, 0, .1); bpy.data.objects["BallHalf_a"].location = (.2, 0, .13); bpy.data.objects["BallHalf_a"].rotation_euler = (2, .3, 0); bpy.data.objects["BallHalf_b"].location = (.2, 0, .28)
hd.data.materials[0].node_tree.nodes["Principled BSDF"].inputs[0].default_value = (.8, .12, .02, 1); ball.data.materials[0].node_tree.nodes["Principled BSDF"].inputs[0].default_value = (1, .2, .01, 1)
bpy.context.scene.collection.objects[0]; shoot(os.path.join(HERE, "out", "gear.png"), (.1, -1.6, .35), (0, 0, .06), 52, (1200, 700))
for o in parts: o.hide_render = True
frame.hide_render = net.hide_render = False; shoot(os.path.join(HERE, "out", "net.png"), (-2.5, -2.6, 1.9), (.4, 0, .7), 38, (900, 700))
print("BUILD gear done")
