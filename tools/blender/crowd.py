"""Spectators: a few real bodies in winter clothes, cut down to about 1300 triangles, sitting, with a second standing-and-cheering shape. run.sh crowd.py"""
import sys, os, random, glob; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
import numpy as np
clear()
PEOPLE = [("m", .45, .55, "caucasian", "middleage_caucasian_male", "male_casualsuit01", "short02", "toque"), ("f", .5, .5, "caucasian", "young_caucasian_female", "female_casualsuit01", "long01", None), ("m", .5, .7, "caucasian", "young_caucasian_male", "male_casualsuit04", "short04", "cap"),
    ("f", .7, .6, "caucasian", "middleage_caucasian_female", "female_casualsuit01", "bob01", "toque"), ("m", .5, .45, "african", "young_african_male", "male_casualsuit05", "short01", None), ("f", .45, .5, "asian", "young_asian_female", "female_casualsuit01", "ponytail01", "toque"),
    ("m", .8, .65, "caucasian", "old_caucasian_male", "male_worksuit01", "short03", "cap"), ("k", .19, .5, "caucasian", "young_caucasian_male", "male_casualsuit03", "short02", "toque")]
def pixels(path):
    im = bpy.data.images.load(path); a = np.empty(im.size[0] * im.size[1] * 4, "f4"); im.pixels.foreach_get(a); return a.reshape(im.size[1], im.size[0], 4)
def colour(o, tex, fallback=(.3, .3, .3)):
    """Average the texture onto the vertices."""
    n = len(o.data.vertices); s = np.zeros((n, 3)); c = np.zeros(n); uv = o.data.uv_layers[0].data if o.data.uv_layers else None
    if tex is None or uv is None: return np.tile(np.array(fallback), (n, 1))
    H_, W_ = tex.shape[:2]
    for i, lp in enumerate(o.data.loops):
        u, v = uv[i].uv; s[lp.vertex_index] += tex[int(v % 1 * (H_ - 1)), int(u % 1 * (W_ - 1)), :3]; c[lp.vertex_index] += 1
    return s / np.maximum(c, 1)[:, None]
def write(o, cols, coat):
    a = o.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
    for i, c in enumerate(cols): a.data[i].color_srgb = (*[float(max(0, min(1, x))) for x in c], 0.0 if coat[i] else 1.0)
    for u in list(o.data.uv_layers): o.data.uv_layers.remove(u)
done = []
for idx, (sex, age, weight, race, skin, suit, hair, hat) in enumerate(PEOPLE):
    before = set(bpy.data.objects)
    b, rig = human(gender=0.0 if sex == "f" else 1.0, age=age, muscle=.5, weight=weight, height=.5, proportions=.5, race=race)
    J = {x.name: rig.matrix_world @ x.head_local for x in rig.data.bones}; bits = []
    s = H.add_mhclo_asset(glob.glob(DATA + "/clothes/%s/*.mhclo" % suit)[0], b, asset_type="Clothes", subdiv_levels=0)
    sh = H.add_mhclo_asset(glob.glob(DATA + "/clothes/shoes0%d/*.mhclo" % (1 + idx % 4))[0], b, asset_type="Clothes", subdiv_levels=0)
    hr = H.add_mhclo_asset(glob.glob(DATA + "/hair/%s/*.mhclo" % hair)[0], b, asset_type="Hair", subdiv_levels=0)
    waist = J["pelvis"].z + .02
    for o, path, kind in ((b, glob.glob(DATA + "/skins/%s/*diffuse*.png" % skin)[0], "skin"), (s, (glob.glob(DATA + "/clothes/%s/*diffuse*.png" % suit) or glob.glob(DATA + "/clothes/%s/*.png" % suit))[0], "suit"),
                          (sh, (glob.glob(DATA + "/clothes/shoes0%d/*.png" % (1 + idx % 4)) or [None])[0], "shoes"), (hr, (glob.glob(DATA + "/hair/%s/*diffuse*.png" % hair) or glob.glob(DATA + "/hair/%s/*.png" % hair) or [None])[0], "hair")):
        for m in list(o.modifiers):
            if m.type in ("ARMATURE", "SUBSURF"): o.modifiers.remove(m)
        c = flat(o, kind); c.modifiers.clear(); c.parent = None; cols = colour(c, pixels(path) if path else None); coat = np.zeros(len(c.data.vertices), bool)
        if kind == "suit":
            z = np.array([v.co.z for v in c.data.vertices]); coat = z > waist; lum = cols.mean(1, keepdims=True); cols[coat] = .62 + (lum[coat] - lum[coat].mean()) * .5
            cols[~coat] = cols[~coat] * .55 + np.array([.05, .06, .09]); puff(c, lambda co, n: .02 if co.z > waist else .004)
        if kind == "hair": cols = cols * .8
        if kind == "skin":
            el, wr = J["upperarm_l"].x + .01, J["hand_l"].x - .03; ey = [i for i, v in enumerate(c.data.vertices) if cols[i][0] > .45 and cols[i][1] < .32 and v.co.z > J["head"].z]
            for i in ey: cols[i] = (.16, .11, .09)
            for i, v in enumerate(c.data.vertices):
                if el < abs(v.co.x) < wr and v.co.z < J["neck_01"].z: coat[i] = True; cols[i] = .6
            puff(c, lambda co, n: .012 if el < abs(co.x) < wr and co.z < J["neck_01"].z else 0)
        if kind == "skin": puff(c, lambda co, n: -.003 if co.z < J["neck_01"].z - .05 else 0)
        if kind == "hair" and hat:                              # no hair above the brim
            line = J["head"].z + .10; keep = [i for i, v in enumerate(c.data.vertices) if v.co.z < line]; write(c, cols, coat); edit(c, lambda bm: bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z >= line], context="VERTS") and None); bits.append(c); continue
        write(c, cols, coat); bits.append(c)
    top = max(v.co.z for v in bits[0].data.vertices); eye = J["head"]
    if hat:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=9, radius=1); o = bpy.context.active_object; r = .097 if sex != "k" else .092; o.scale = (r, r * 1.16, .125 if hat == "toque" else .10); o.location = (0, eye.y - .01, top - .085); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        z0 = top - .085 + (-.008 if hat == "toque" else .02); cut(o, (0, 0, z0), (0, 0, -1)); hats = [o]
        if hat == "toque": bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=.034, location=(0, eye.y, top + .06)); hats.append(bpy.context.active_object)
        else: bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=.085, depth=.008, location=(0, eye.y - .135, z0 + .012)); hats.append(bpy.context.active_object)
        o = join(hats, "hat"); n = len(o.data.vertices); band = [v.co.z < z0 + .035 or v.co.z > top + .025 for v in o.data.vertices]
        write(o, np.array([(.9, .9, .9) if x and hat == "toque" else (.55, .55, .55) for x in band]), np.array([True] * n)); o.vertex_groups.clear(); g = o.vertex_groups.new(name="head"); g.add(range(n), 1.0, "REPLACE"); bits.append(o)
    names = [x.name for x in rig.data.bones]
    for o in bits:
        if not o.vertex_groups or o.name.startswith("hair"): o.vertex_groups.clear(); o.vertex_groups.new(name="head").add(range(len(o.data.vertices)), 1.0, "REPLACE")
    one = join(bits, "fan%d" % idx)
    for g in list(one.vertex_groups):
        if g.name not in names: one.vertex_groups.remove(g)
    tris = sum(len(p.vertices) - 2 for p in one.data.polygons); mod(one, "DECIMATE", ratio=min(1, 1500 / tris), use_collapse_triangulate=True); one.data.materials.clear(); smooth(one)
    am = one.modifiers.new("a", "ARMATURE"); am.object = rig; one.parent = None; rng = random.Random(idx)
    def turn(bone, axis, deg):
        bpy.context.view_layer.update(); p = rig.pose.bones[bone]; h = p.head.copy(); p.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-h) @ p.matrix; bpy.context.view_layer.update()
    def points():
        dg = bpy.context.evaluated_depsgraph_get(); e = one.evaluated_get(dg); m = e.to_mesh(); r = [v.co.copy() for v in m.vertices]; e.to_mesh_clear(); return r
    for sd, sg in (("l", 1), ("r", -1)):
        turn("thigh_" + sd, "X", -82); turn("thigh_" + sd, "Z", -sg * rng.uniform(-4, 9)); turn("calf_" + sd, "X", rng.uniform(74, 88)); turn("upperarm_" + sd, "Y", sg * 32); turn("upperarm_" + sd, "X", -rng.uniform(12, 28)); turn("lowerarm_" + sd, "X", -rng.uniform(30, 52)); turn("lowerarm_" + sd, "Z", -sg * rng.uniform(18, 34))
    turn("spine_01", "X", rng.uniform(3, 9)); turn("spine_03", "X", rng.uniform(2, 6)); turn("neck_01", "X", -4)
    sit = points(); low = min(p.z for p in sit); hip = (rig.pose.bones["thigh_l"].head + rig.pose.bones["thigh_r"].head) / 2; dz = -low if hip.z - low > .46 else .53 - hip.z; sit = [p + Vector((0, -hip.y, dz)) for p in sit]
    for p in rig.pose.bones: p.matrix_basis.identity()
    up = rng.choice([(112, 112), (105, 118), (100, 40), (118, 108)])
    for sd, sg, a in (("l", 1, up[0]), ("r", -1, up[1])): turn("upperarm_" + sd, "Y", -sg * a); turn("lowerarm_" + sd, "Y", sg * rng.uniform(-20, 25)); turn("thigh_" + sd, "Y", sg * 3)
    turn("spine_01", "X", -5); std = points(); low = min(p.z for p in std); std = [p + Vector((0, -.22, -low)) for p in std]
    for p in rig.pose.bones: p.matrix_basis.identity()                             # and just standing there: arms down, or hands in their pockets
    way = idx % 2
    for sd, sg in (("l", 1), ("r", -1)): turn("upperarm_" + sd, "Y", sg * (40, 34, 30)[way]); turn("upperarm_" + sd, "X", (-6, 8, -22)[way]); turn("lowerarm_" + sd, "X", (-14, -38, -82)[way]); turn("lowerarm_" + sd, "Z", sg * (0, 14, 58)[way]); turn("thigh_" + sd, "Y", -sg * 2)
    turn("neck_01", "X", 5); idle = points(); low = min(p.z for p in idle); idle = [p + Vector((0, -.22, -low)) for p in idle]
    one.modifiers.clear(); one.vertex_groups.clear()
    for v, p in zip(one.data.vertices, sit): v.co = p
    one.shape_key_add(name="Basis"); k = one.shape_key_add(name="cheer")
    for i, p in enumerate(std): k.data[i].co = p
    k = one.shape_key_add(name="idle")
    for i, p in enumerate(idle): k.data[i].co = p
    for q in one.data.shape_keys.key_blocks[1:]: q.value = 0
    mat(one, "fan"); done.append(one); print("BUILD fan", idx, len(one.data.vertices), len(one.data.polygons), "seat", round(min(p.z for p in sit if abs(p.y) < .1), 2), flush=True)
    for o in set(bpy.data.objects) - before - {one}: bpy.data.objects.remove(o)
export(done, os.path.join(OUT, "crowd.glb"))
m = done[0].data.materials[0]; nt = m.node_tree; a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"; nt.links.new(a.outputs[0], nt.nodes["Principled BSDF"].inputs[0])
for i, o in enumerate(done):
    o.location = (i * .75 - 2.6, 0, 0); c = o.copy(); c.data = o.data.copy(); bpy.context.scene.collection.objects.link(c); c.location = (i * .75 - 2.6, 1.6, 0); c.data.shape_keys.key_blocks["cheer" if i % 2 else "idle"].value = 1
shoot(os.path.join(HERE, "out", "crowd.png"), (0, -8, 2.6), (0, .4, .85), 45, (1500, 700))
