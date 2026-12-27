"""The hats people throw after a hat trick: a toque, a ball cap and a cowboy hat. Each stands on its opening at 0. White = the hat's own colour, darker = the band and the inside."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
clear(); parts = []
def ramp(x, a, b): t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def turned(name, prof, N, shape=lambda x, y, z, k: (x, y, z)):
    """A shape spun round the upright. prof: (radius, height) from the outside bottom over the top; the inside is the same a bit smaller."""
    vs, fs = [], []; both = [(r, z) for r, z in prof] 
    for r, z in both:
        for i in range(N): a = math.tau * i / N; vs.append(shape(math.cos(a) * r, math.sin(a) * r, z, i))
    for j in range(len(both) - 1):
        for i in range(N): fs.append((j * N + i, j * N + (i + 1) % N, (j + 1) * N + (i + 1) % N, (j + 1) * N + i))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); o = link(me, name); mod(o, "SOLIDIFY", thickness=.006, offset=-1); smooth(o); return o
def ribs(x, y, z, i): k = 1 + (.022 if i % 2 else -.022); return x * k * .92, y * k * 1.08, z
t = turned("t", [(.112, 0), (.118, .012), (.119, .055), (.113, .068), (.108, .070), (.107, .10), (.100, .14), (.082, .18), (.052, .207), (.015, .217)], 36, ribs)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=.036, location=(0, 0, .238)); p = bpy.context.active_object
for v in p.data.vertices: v.co *= 1 + .12 * math.sin(v.index * 7.3)
t = join([t, p], "Toque"); paint(t, lambda co, n: (.45, .45, .45) if co.z < .069 else (1, 1, 1)); parts.append(t)
c = turned("c", [(.098, 0), (.100, .03), (.097, .065), (.083, .10), (.055, .122), (.020, .131), (.002, .132)], 24, lambda x, y, z, i: (x * .92, y * 1.08, z))
vs, fs = [], []
for j in range(5):                                       # the peak, bent down at the sides
    for i in range(13):
        a = math.pi * (i / 12) ; r = j / 4; x = math.cos(a) * .088; out = .072 * r * math.sin(a) ** .6
        vs.append((x * (1 - .10 * r), -math.sin(a) * .100 - out, .006 - .020 * (x / .09) ** 2 * r - .010 * r))
for j in range(4):
    for i in range(12): fs.append((j * 13 + i, j * 13 + i + 1, j * 13 + 14 + i, j * 13 + 13 + i))
me = bpy.data.meshes.new("peak"); me.from_pydata(vs, [], fs); k = link(me, "peak"); mod(k, "SOLIDIFY", thickness=.004); smooth(k)
bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=.009, location=(0, 0, .133)); b = bpy.context.active_object
cap = join([c, k, b], "Cap"); paint(cap, lambda co, n: (.5, .5, .5) if co.y < -.112 or co.z > .1335 else (1, 1, 1)); parts.append(cap)
def brim(x, y, z, i):
    r = math.hypot(x, y)
    if r > .105: z += .045 * (abs(x) / .19) ** 2 * ramp(r, .11, .19) - .018 * (abs(y) / .19) ** 2 * ramp(r, .11, .19)      # rolled up at the sides, dipping front and back
    if z > .10: z -= .030 * math.exp(-(x / .022) ** 2) * ramp(z, .10, .13); x *= 1 - .18 * ramp(-y, .0, .09)                 # the crease, and pinched at the front
    return x * .88, y * 1.10, z
w = turned("w", [(.190, .006), (.170, .003), (.145, .001), (.118, 0), (.104, .004), (.100, .02), (.098, .05), (.094, .085), (.088, .115), (.074, .135), (.050, .141), (.025, .141), (.002, .141)], 40, brim); w.name = "Cowboy"
paint(w, lambda co, n: (.28, .28, .28) if .006 < co.z < .034 and math.hypot(co.x / .88, co.y / 1.1) < .106 else (1, 1, 1)); parts.append(w)
for o in parts: low = min(v.co.z for v in o.data.vertices); mat(o, "hat", (.8, .8, .8)); print("BUILD", o.name, len(o.data.vertices)); [setattr(v.co, "z", v.co.z - low) for v in o.data.vertices]
export(parts, os.path.join(OUT, "hats.glb"))
