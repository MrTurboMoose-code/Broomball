import bpy, sys, os, json
from bl_ext.blender_org.mpfb.services.humanservice import HumanService as H
from bl_ext.blender_org.mpfb.services.targetservice import TargetService as T
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
m=T.get_default_macro_info_dict(); m.update(gender=1.0,age=0.5,muscle=0.7,weight=0.5,height=0.55,proportions=0.7); m["race"]={"asian":0,"caucasian":1.0,"african":0}
b=H.create_human(macro_detail_dict=m)
r=H.add_builtin_rig(b,"game_engine")
print("VERTS",len(b.data.vertices),len(b.data.polygons), b.dimensions[:])
for bn in r.data.bones: print("BONE",bn.name,bn.parent.name if bn.parent else None,[round(x,3) for x in (r.matrix_world@bn.head_local)],[round(x,3) for x in (r.matrix_world@bn.tail_local)])
print("GROUPS",[g.name for g in b.vertex_groups][:400])
