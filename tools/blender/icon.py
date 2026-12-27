"""The game's icon: a broom and the ball. run.sh icon.py, then it's saved to assets/icon.png and icon.ico"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
clear(); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, "gear.glb"))
O = bpy.data.objects
for o in list(O):
    if o.name not in ("Head_teardrop", "Ball", "Shaft_aluminum"): O.remove(o)
def paint_it(o, c, r):
    o.data.materials.clear(); m = bpy.data.materials.new(o.name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Coat Weight"].default_value = .4; o.data.materials.append(m)
h, b, s = O["Head_teardrop"], O["Ball"], O["Shaft_aluminum"]
paint_it(h, (.02, .10, .50), .4); paint_it(b, (1, .17, .01), .35); paint_it(s, (.75, .77, .8), .3)
for o in (h, b, s): o.rotation_mode = "XYZ"; o.parent = None
import math
turn = Matrix.Rotation(math.radians(-32), 4, "Y")
h.matrix_world = Matrix.Translation((-.035, 0, -.03)) @ turn; s.matrix_world = Matrix.Translation(Vector((-.035, 0, -.03)) + (turn @ Vector((0, 0, .57)))) @ turn
b.matrix_world = Matrix.Translation((.075, -.05, -.115)) @ Matrix.Scale(.9, 4)
sc = bpy.context.scene; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.8, .88, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
for loc, e, sz in (((-.6, -1.2, 1.2), 26, .5), ((1.2, -.3, .3), 14, .3)):
    d = bpy.data.lights.new("l", "AREA"); d.energy = e; d.size = sz; o = O.new("l", d); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
c = O.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(c); c.location = (0, -2, 0); c.rotation_euler = (math.pi / 2, 0, 0); c.data.type = "ORTHO"; c.data.ortho_scale = .42; sc.camera = c
sc.render.engine = "CYCLES"; sc.cycles.samples = 64; sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = 512; sc.view_settings.view_transform = "Standard"
sc.render.filepath = os.path.join(HERE, "out", "icon.png"); bpy.ops.render.render(write_still=True)
