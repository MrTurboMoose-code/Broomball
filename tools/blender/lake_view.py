"""The far shore of the lake, seen from the ice: wooded valley sides, a dam and a few roofs at one end, cottages along the water. One wide picture.
run.sh lake_view.py [quick]     Writes out/lake_band.png (see-through sky, 360 degrees round, from 4 below to 24 above level). tools/gen_places_art.py makes the game's picture from it."""
import sys, os, random, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
from lake_sky import *
from mathutils import noise as N
import time
t0 = time.time(); QUICK = "quick" in sys.argv; rnd = random.Random(31); clear()
def log(*a): print("BUILD view", round(time.time() - t0, 1), *a, flush=True)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(min(max((x - a) / (b - a), 0), 1))
def shore(x):                                                                          # how far from the middle of the lake its sides are, along it
    return 175 + 50 * math.sin(x * .0052 + .6) + 24 * math.sin(x * .017 + 2) - 60 * ss(500, 1100, x)
def land(x, y):                                                                        # height above the ice
    bend = 130 * ss(350, 1200, x) * 1.6; y -= bend; s = 1 if y > 0 else -1; d = abs(y) - shore(x) * (1.0 if s > 0 else 1.12); n = N.noise(Vector((x * .0040, y * .0040, 3))) + .5 * N.noise(Vector((x * .011, y * .011, 7)))
    side = (62 if s > 0 else 78) * ss(0, 420, d) * (1 + .38 * n) + 3.2 * ss(0, 24, d) + 26 * ss(400, 1200, d)
    end = -230 - .12 * abs(y); dam = 5.5 * ss(0, 14, end - x) + 34 * ss(420, 1000, end - x) * (1 + .4 * n); far = 74 * ss(1150, 1600, x) * (1 + .4 * n)
    return max(side, dam if d < 60 else side, far) - .3 + .8 * N.noise(Vector((x * .06, y * .06, 0))) * ss(0, 40, max(d, end - x))
RR = [150 * 1.052 ** k for k in range(56)]; A = 720; vs = []; fs = []
for r in RR:
    for k in range(A): a = math.tau * k / A; x, y = math.cos(a) * r, math.sin(a) * r; vs.append((x, y, land(x, y)))
for i in range(len(RR) - 1):
    for k in range(A): j = (k + 1) % A; fs.append((i * A + k, i * A + A + k, i * A + A + j, i * A + j))
def hazed(nm, col, haze=.34):                                                          # further away = paler
    m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = 1; b.inputs["Specular IOR Level"].default_value = 0
    cd = nt.nodes.new("ShaderNodeCameraData"); mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 180; mr.inputs[2].default_value = 1700; mr.inputs[4].default_value = haze * 1.9; em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = (.62, .70, .80, 1); em.inputs[1].default_value = .95
    mx = nt.nodes.new("ShaderNodeMixShader"); nt.links.new(cd.outputs["View Distance"], mr.inputs[0]); nt.links.new(mr.outputs[0], mx.inputs[0]); nt.links.new(b.outputs[0], mx.inputs[1]); nt.links.new(em.outputs[0], mx.inputs[2]); nt.links.new(mx.outputs[0], nt.nodes["Material Output"].inputs[0]); return m
SNOW, BARK, TWIG, SPRUCE, WALL, ROOF, DARK, CONC = [hazed(*a) for a in (("snow", (.86, .88, .92)), ("bark", (.40, .36, .31)), ("twig", (.24, .185, .165)), ("spruce", (.035, .060, .038)), ("wall", (.45, .30, .22)), ("roof", (.88, .90, .94)), ("dark", (.05, .05, .06)), ("conc", (.42, .41, .39)))]
me = bpy.data.meshes.new("land"); me.from_pydata(vs, [], fs); me.materials.append(SNOW); o = link(me, "land"); smooth(o)
def mesh(nm, chunks):
    vs, fs, ms = [], [], []; mats = [c[2] for c in chunks]
    for k, (v, f, m) in enumerate(chunks): n = len(vs); vs += v; fs += [tuple(i + n for i in g) for g in f]; ms += [k] * len(f)
    me = bpy.data.meshes.new(nm); me.from_pydata(vs, [], fs); [me.materials.append(m) for m in mats]; me.polygons.foreach_set("material_index", ms); return me
def stick(a, b, r0, r1, vs, fs, n=4):
    a, b = Vector(a), Vector(b); d = (b - a).normalized(); s = d.cross(Vector((0, 0, 1))); s = s.normalized() if s.length > .01 else Vector((1, 0, 0)); u = s.cross(d); i = len(vs)
    for p, r in ((a, r0), (b, r1)): vs += [tuple(p + s * math.cos(math.tau * k / n) * r + u * math.sin(math.tau * k / n) * r) for k in range(n)]
    fs += [(i + k, i + (k + 1) % n, i + n + (k + 1) % n, i + n + k) for k in range(n)]
def poplar(seed):                                                                      # bare: a pale trunk and a brush of thin twigs
    q = random.Random(seed); bv, bf, tv, tf = [], [], [], []; h = q.uniform(8.5, 12); x = y = 0; pts = [(0, 0, -.5)]
    for k in range(1, 6): x += q.uniform(-.25, .25); y += q.uniform(-.25, .25); pts.append((x, y, h * k / 5))
    for k in range(5): stick(pts[k], pts[k + 1], .17 * (1 - k / 6), .17 * (1 - (k + 1) / 6), bv, bf)
    for k in range(20):
        t = q.uniform(.34, .97); i = min(int(t * 5), 4); f = t * 5 - i; p = Vector(pts[i]).lerp(Vector(pts[i + 1]), f); a = q.uniform(0, math.tau); L = (1.05 - t) * 3.0 + .7; e = p + Vector((math.cos(a) * L * .62, math.sin(a) * L * .62, L * .85)); stick(p, e, .055, .022, tv, tf, 3)
        for _ in range(7): g = p.lerp(e, q.uniform(.3, 1)); a2 = a + q.uniform(-1.3, 1.3); l2 = q.uniform(.5, 1.3); stick(g, g + Vector((math.cos(a2) * l2 * .6, math.sin(a2) * l2 * .6, l2 * .8)), .026, .012, tv, tf, 3)
    return mesh("poplar", [(bv, bf, BARK), (tv, tf, TWIG)])
def spruce(seed):
    q = random.Random(seed); v, f, sv, sf = [], [], [], []; h = q.uniform(9, 15); L = 13; n = 11
    for k in range(L):
        z = h * (.08 + .90 * k / L); r = (1 - k / L) ** .85 * h * .20 + .12; i = len(v); v.append((0, 0, z + h * .15))
        for j in range(n): a = math.tau * (j + .5 * (k % 2)) / n + q.uniform(-.1, .1); rr = r * q.uniform(.72, 1.12); v.append((math.cos(a) * rr, math.sin(a) * rr, z - rr * .28))
        f += [(i, i + 1 + j, i + 1 + (j + 1) % n) for j in range(n)]
        if k % 2: i = len(sv); sv.append((0, 0, z + h * .155)); sv += [(p[0] * .66, p[1] * .66, p[2] + .24 * r + .1) for p in v[-n:]]; sf += [(i, i + 1 + j, i + 1 + (j + 1) % n) for j in range(0, n, 2)]
    return mesh("spruce", [(v, f, SPRUCE), (sv, sf, SNOW)])
P = [poplar(k) for k in range(7)]; S = [spruce(k + 50) for k in range(5)]; many = 0; col = bpy.context.scene.collection
def plant(me, x, y, s): o = bpy.data.objects.new("t", me); o.location = (x, y, land(x, y) - .1); o.rotation_euler = (0, 0, rnd.uniform(0, 6.28)); o.scale = (s * rnd.uniform(.85, 1.15),) * 2 + (s,); col.objects.link(o)
for _ in range(9000 if QUICK else 170000):
    r = 170 * (1700 / 170) ** (rnd.random() ** .92); a = rnd.uniform(0, math.tau); x, y = math.cos(a) * r, math.sin(a) * r; h = land(x, y)
    if h < 1.4: continue
    c = N.noise(Vector((x * .0085, y * .0085, 11))) + .55 * N.noise(Vector((x * .03, y * .03, 5))); steep = ss(2, 26, h)
    if c < .16 - .42 * steep: continue                                                 # woods in patches, thick on the slopes, open fields between
    e = N.noise(Vector((x * .012, y * .012, 23))) + .2 * rnd.random(); plant(rnd.choice(S if e > .43 else P), x, y, rnd.uniform(.7, 1.25)); many += 1
log("trees", many)
def house(x, y, w, d, h, t, wall=WALL):
    v = [(sx * w / 2, sy * d / 2, z) for z in (-1, h) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, -d / 2, h + w * .38), (0, d / 2, h + w * .38)]; f = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 8), (6, 7, 9)]; g = .5
    rv = [(sx * (w / 2 + g), sy * (d / 2 + g), h - .2) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, -d / 2 - g, h + w * .38 + .25), (0, d / 2 + g, h + w * .38 + .25)]; rf = [(1, 2, 5, 4), (3, 0, 4, 5)]
    dv = [(sx * w / 2 * 1.01, y0, z) for sx in (1, -1) for y0 in (-d * .3, d * .1) for z in (1, 2.2)]; dv = [p for sx in (1, -1) for y0 in (-d * .3, d * .12) for p in ((sx * w / 2 * 1.01, y0, 1.0), (sx * w / 2 * 1.01, y0 + 1.3, 1.0), (sx * w / 2 * 1.01, y0 + 1.3, 2.2), (sx * w / 2 * 1.01, y0, 2.2))]
    o = bpy.data.objects.new("house", mesh("house", [(v, f, wall), (rv, rf, ROOF), (dv, [(k, k + 1, k + 2, k + 3) for k in range(0, 16, 4)], DARK)])); o.location = (x, y, max(land(x, y), .3)); o.rotation_euler = (0, 0, t); col.objects.link(o)
walls = [WALL] + [hazed("w%d" % k, c) for k, c in enumerate(((.62, .60, .55), (.16, .24, .32), (.40, .10, .07), (.52, .46, .30), (.20, .28, .20)))]
for k in range(15):                                                                    # cottages along the north shore, the town past the dam
    x = -170 + k * 47 + rnd.uniform(-9, 9); y = shore(x) + 130 * ss(350, 1200, x) * 1.6 + rnd.uniform(16, 30); house(x, y, rnd.uniform(6, 8.5), rnd.uniform(8, 11), rnd.uniform(2.8, 4.2), rnd.uniform(-.4, .4), rnd.choice(walls))
for k in range(34): house(-275 - rnd.random() ** 1.3 * 330, rnd.uniform(-190, 170), rnd.uniform(7, 10), rnd.uniform(9, 14), rnd.uniform(3, 6), rnd.uniform(0, 3), rnd.choice(walls))
def block(x, y, w, d, z0, z1, m): v = [(x + sx * w / 2, y + sy * d / 2, z) for z in (z0, z1) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; col.objects.link(bpy.data.objects.new("b", mesh("b", [(v, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], m)])))
for k in range(7): block(-236, -46 + k * 6.5, 6, 1.1, 0, 6.6, CONC)                     # the spillway, and a walkway over it
block(-236, -26.5, 3.0, 45, 6.6, 7.2, CONC)
sc = bpy.context.scene; sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True; sky_nodes(sc.world, .62); sun_lamp(6.2)
cam = bpy.data.objects.new("pano", bpy.data.cameras.new("pano")); col.objects.link(cam); cam.location = (0, 0, 4.0); cam.rotation_euler = (math.pi / 2, 0, 0); cam.data.type = "PANO"; cam.data.clip_end = 6000
cam.data.panorama_type = "EQUIRECTANGULAR"; cam.data.latitude_min = math.radians(-4); cam.data.latitude_max = math.radians(24); sc.camera = cam
sc.render.engine = "CYCLES"; c = sc.cycles; c.max_bounces = 3; c.samples = 24 if QUICK else 96; c.use_denoising = False; sc.render.film_transparent = True
pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "OPTIX"; pr.get_devices()
for d in pr.devices: d.use = d.type == "OPTIX"
c.device = "GPU"; sc.render.resolution_x, sc.render.resolution_y = (4096, 358) if QUICK else (8192, 717); sc.render.resolution_percentage = 100
sc.view_settings.view_transform = "Standard"; sc.view_settings.exposure = -.72; sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"; sc.render.filepath = os.path.join(HERE, "out", "lake_band.png"); bpy.ops.render.render(write_still=True); log("done")
