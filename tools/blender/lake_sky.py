"""The winter sky over the lake, the same for the rink (hall_lake.py) and the far shore (lake_view.py)."""
import bpy
from mathutils import Vector
SUN = Vector((-.62, -.66, .42)).normalized()                                 # low and to the south-west. Same in data/looks.json
def sky_nodes(w, power):                                                                # darker blue overhead, pale at the hills. Also used by lake_view.py
    nt = w.node_tree; bg = nt.nodes["Background"]; tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); rp = nt.nodes.new("ShaderNodeValToRGB"); e = rp.color_ramp.elements
    e[0].position = 0; e[0].color = (.82, .84, .86, 1); e[1].position = 1; e[1].color = (.14, .25, .48, 1); m = e.new(.16); m.color = (.56, .68, .82, 1); m = e.new(.45); m.color = (.27, .41, .65, 1)
    nt.links.new(tc.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs[2], rp.inputs[0]); nt.links.new(rp.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = power
def sun_lamp(power):
    d = bpy.data.lights.new("sun", "SUN"); d.energy = power; d.angle = .02; d.color = (1, .87, .68); o = bpy.data.objects.new("sun", d); bpy.context.scene.collection.objects.link(o); o.rotation_euler = SUN.to_track_quat("Z", "Y").to_euler()
