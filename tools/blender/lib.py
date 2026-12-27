"""Shared helpers for the Blender build scripts."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from bl_ext.blender_org.mpfb.services.humanservice import HumanService as H
from bl_ext.blender_org.mpfb.services.targetservice import TargetService as T
HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "home/extensions/.user/blender_org/mpfb/data")
OUT = os.path.join(HERE, "..", "..", "assets", "models")
os.makedirs(OUT, exist_ok=True)

def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)

def human(rig="game_engine", **kw):
    m = T.get_default_macro_info_dict()
    race = kw.pop("race", "caucasian")
    m.update(kw); m["race"] = {k: 1.0 if k == race else 0.0 for k in ("asian", "caucasian", "african")}
    b = H.create_human(macro_detail_dict=m)
    r = H.add_builtin_rig(b, rig)
    return b, r

def active(o):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o

def link(me, name):
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def flat(o, name):
    """A plain copy with modifiers and shape keys applied."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    c = link(me, name); c.matrix_world = o.matrix_world
    for g in o.vertex_groups:
        if g.name not in c.vertex_groups: c.vertex_groups.new(name=g.name)
    return c

def human_part(base, group, name):
    """Copy of the faces whose corners are all in a vertex group (works for the hidden helper shapes too)."""
    hid = [m for m in base.modifiers]
    old = [(m, m.show_viewport) for m in hid]
    for m in hid: m.show_viewport = False
    bpy.context.view_layer.update()
    c = flat(base, name)
    for m, v in old: m.show_viewport = v
    gi = base.vertex_groups[group].index
    keep = {v.index for v in c.data.vertices if any(g.group == gi and g.weight > .5 for g in v.groups)}
    bm = bmesh.new(); bm.from_mesh(c.data); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context="VERTS")
    bm.to_mesh(c.data); bm.free()
    return c

def edit(o, fn):
    bm = bmesh.new(); bm.from_mesh(o.data); r = fn(bm); bm.to_mesh(o.data); bm.free(); o.data.update(); return r

def cut(o, co, no, fill=False):
    """Throw away everything on the side `no` points to."""
    def f(bm):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, clear_outer=True)
        if fill: bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
    edit(o, f)

def mod(o, kind, **kw):
    active(o); m = o.modifiers.new(kind, kind)
    for k, v in kw.items(): setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier=m.name)

def remesh(o, size, smooth=6, factor=.5):
    mod(o, "REMESH", mode="VOXEL", voxel_size=size)
    if smooth: mod(o, "SMOOTH", factor=factor, iterations=smooth)

def puff(o, fn):
    """Push every point out along its normal by fn(position, normal) metres."""
    o.data.update(); n = [v.normal.copy() for v in o.data.vertices]
    for v, k in zip(o.data.vertices, n): v.co += k * fn(v.co, k)
    o.data.update()

def biggest(o):
    def f(bm):
        left = set(bm.verts); best = set()
        while left:
            s = [left.pop()]; isle = set(s)
            while s:
                for e in s.pop().link_edges:
                    for w in e.verts:
                        if w in left: left.discard(w); isle.add(w); s.append(w)
            if len(isle) > len(best): best = isle
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in best], context="VERTS")
    edit(o, f)

def weights_from(src, dst, names, smooth=3):
    for g in names:
        if g not in dst.vertex_groups: dst.vertex_groups.new(name=g)
    active(dst); src.select_set(True); bpy.context.view_layer.objects.active = src
    for g in list(src.vertex_groups):
        if g.name not in names: src.vertex_groups.remove(g)
    bpy.ops.object.data_transfer(data_type="VGROUP_WEIGHTS", vert_mapping="POLYINTERP_NEAREST", layers_select_src="ALL", layers_select_dst="NAME")
    active(dst)
    if smooth:
        bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
        bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=.5, repeat=smooth)
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

def rigid(o, bone):
    o.vertex_groups.clear(); g = o.vertex_groups.new(name=bone); g.add(range(len(o.data.vertices)), 1.0, "REPLACE")

def bind(o, rig):
    for m in list(o.modifiers): o.modifiers.remove(m)
    o.parent = rig; m = o.modifiers.new("Armature", "ARMATURE"); m.object = rig

def smooth(o, on=True):
    for p in o.data.polygons: p.use_smooth = on

def paint(o, fn, name="Color"):
    """Vertex colours from fn(position, normal) -> (r, g, b[, a]) in sRGB."""
    a = o.data.color_attributes.get(name) or o.data.color_attributes.new(name, "BYTE_COLOR", "POINT")
    for v in o.data.vertices:
        c = tuple(fn(v.co, v.normal)); a.data[v.index].color_srgb = c if len(c) == 4 else c + (1,)
    o.data.color_attributes.active_color = a

def uvs(o, name, fn, face=None):
    """fn(vertex index) -> (u, v). Stored so Godot sees the same v (glTF flips it). face(list of values) may fix up one face's corners together."""
    l = o.data.uv_layers.get(name) or o.data.uv_layers.new(name=name)
    for p in o.data.polygons:
        vals = [fn(o.data.loops[i].vertex_index) for i in p.loop_indices]
        if face: vals = face(vals)
        for i, (u, v) in zip(p.loop_indices, vals): l.data[i].uv = (u, 1.0 - v)

def move_weights(o, pairs, where=lambda co: 1.0):
    """pairs: {from: (to, share)}. Hands part of one bone's pull to another."""
    for a, (b, k) in pairs.items():
        if a not in o.vertex_groups: continue
        ga = o.vertex_groups[a]; gb = o.vertex_groups.get(b) or o.vertex_groups.new(name=b); ia = ga.index
        for v in o.data.vertices:
            w = next((g.weight for g in v.groups if g.group == ia), 0) * k * where(v.co)
            if w > 0: gb.add([v.index], w, "ADD"); ga.add([v.index], w, "SUBTRACT")

def mat(o, name, col=(.8, .8, .8), rough=.6, metal=0.0):
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name); m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    o.data.materials.clear(); o.data.materials.append(m); return m

def tube(points, r, sides=8, closed=False, name="tube"):
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = max(0, sides // 4 - 1); cu.use_fill_caps = True
    s = cu.splines.new("POLY"); s.points.add(len(points) - 1); s.use_cyclic_u = closed
    for p, q in zip(s.points, points): p.co = (*q, 1)
    o = link(cu, name); active(o); bpy.ops.object.convert(target="MESH"); return bpy.context.view_layer.objects.active

def join(objs, name):
    active(objs[0])
    for o in objs: o.select_set(True)
    bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = name; o.data.name = name; return o

def cloth(o, solid, pin, frames=40, gap=.004, bend=.3, tension=12, mass=.25, shrink=0.0, grav=1.0):
    c = solid.modifiers.new("Collision", "COLLISION"); solid.collision.thickness_outer = gap; solid.collision.cloth_friction = 12
    g = o.vertex_groups.new(name="_pin")
    for v in o.data.vertices:
        w = pin(v.co)
        if w > 0: g.add([v.index], min(w, 1), "REPLACE")
    active(o); m = o.modifiers.new("Cloth", "CLOTH"); s = m.settings
    s.quality = 5; s.mass = mass; s.tension_stiffness = s.compression_stiffness = tension; s.shear_stiffness = 4; s.bending_stiffness = bend
    s.vertex_group_mass = "_pin"; s.shrink_min = shrink; s.effector_weights.gravity = grav; m.collision_settings.distance_min = gap; m.collision_settings.collision_quality = 2
    m.point_cache.frame_start = 1; m.point_cache.frame_end = frames
    sc = bpy.context.scene; sc.frame_start = 1; sc.frame_end = frames
    for f in range(1, frames + 1): sc.frame_set(f)
    bpy.ops.object.modifier_apply(modifier=m.name); solid.modifiers.remove(c); sc.frame_set(1)
    o.vertex_groups.remove(o.vertex_groups["_pin"])

def export(objs, path):
    for o in objs if isinstance(objs, (list, tuple)) else []:           # Godot needs some UVs on everything for bumps
        if o.type == "MESH" and not o.data.uv_layers:
            l = o.data.uv_layers.new(name="UVMap")
            for lp in o.data.loops: c = o.data.vertices[lp.vertex_index].co; l.data[lp.index].uv = (c.x + c.y * .3, c.z + c.y * .3)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.hide_set(False); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_skins=True,
        export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_tangents=False, export_image_format="AUTO", export_morph=True)

def shoot(path, cam, at, lens=50, res=(700, 900), samples=10):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = samples; s.cycles.use_denoising = True
    try:
        p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "OPTIX"; p.get_devices()
        for d in p.devices: d.use = True
        s.cycles.device = "GPU"
    except Exception as e: print("cpu", e)
    c = bpy.data.objects.get("_cam")
    if not c:
        c = bpy.data.objects.new("_cam", bpy.data.cameras.new("_cam")); s.collection.objects.link(c)
        for loc, e, sz in (((2, -3, 4), 220, 2), ((-3, -1, 3), 90, 2), ((0, 4, 3), 160, 2)):
            l = bpy.data.lights.new("_l", "AREA"); l.energy = e; l.size = sz; lo = bpy.data.objects.new("_l", l); s.collection.objects.link(lo); lo.location = loc
            lo.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        w = bpy.data.worlds.new("_w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .55, .62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .5
    c.location = cam; c.rotation_euler = (Vector(at) - Vector(cam)).to_track_quat("-Z", "Y").to_euler(); c.data.lens = lens; s.camera = c
    s.render.resolution_x, s.render.resolution_y = res; s.render.filepath = path; bpy.ops.render.render(write_still=True)

def untangle(o, solid, gap, leave=()):
    """Push any cloth that has slipped inside the body back out, then ease the join."""
    t = BVHTree.FromObject(solid, bpy.context.evaluated_depsgraph_get()); n = 0; leave = set(leave)
    for _ in range(3):
        for v in o.data.vertices:
            if v.index in leave: continue
            p, nn, i, d = t.find_nearest(v.co)
            if p is not None and d < .08 and (v.co - p).dot(nn) < gap: v.co = p + nn * gap; n += 1
    print("BUILD untangled", n, flush=True); o.data.update()
