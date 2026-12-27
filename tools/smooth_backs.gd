extends SceneTree
## Irons the back of each jersey flat where the name and number go, so folds don't swallow letters. Run it after the player models change:
## godot --headless --path . -s tools/smooth_backs.gd   -> assets/models/jersey_f.res, jersey_g.res, jersey_m.res
func _init() -> void:
	for body: String in ["f", "g", "m"]:
		var n: Node = (load("res://assets/models/player_%s.glb" % body) as PackedScene).instantiate()
		var mi := n.find_child("Jersey", true, false) as MeshInstance3D
		var a := mi.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[0]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = a[4]; var uv2: PackedVector2Array = a[5]; var top := 0.0
		for i in v.size(): if uv2[i].x > 0.02: top = maxf(top, uv[i].y)
		# points that are the same place count as one, so seams stay shut
		var same := {}; var id := PackedInt32Array(); id.resize(v.size()); var at := PackedVector3Array(); var pic := PackedVector2Array(); var amount := PackedFloat32Array(); var next: Array[Dictionary] = []
		for i in v.size():
			var k := v[i].snapped(Vector3.ONE * 0.0001)
			if not same.has(k):
				same[k] = at.size(); at.append(v[i]); pic.append(uv[i]); next.append({})
				var w := smoothstep(-0.36, -0.08, uv2[i].x) * (1.0 - smoothstep(0.0, 0.15, uv2[i].x)) * (1.0 - smoothstep(0.17, 0.215, absf(uv[i].x))) * smoothstep(top - 0.52, top - 0.44, uv[i].y)
				amount.append(w if uv2[i].y > 0.5 else 0.0)
			id[i] = same[k]
		for t in range(0, idx.size(), 3):
			for e in 3:
				var p := id[idx[t + e]]; var q := id[idx[t + (e + 1) % 3]]; next[p][q] = true; next[q][p] = true
		for go in 60:
			var new := at.duplicate(); var new_pic := pic.duplicate()                 # the print moves with the cloth, or the letters go wobbly
			for p in at.size():
				if amount[p] > 0.0 and not next[p].is_empty():
					var m := Vector3.ZERO; var u := Vector2.ZERO
					for q: int in next[p]: m += at[q]; u += pic[q]
					new[p] = at[p].lerp(m / next[p].size(), 0.55 * amount[p]); new_pic[p] = pic[p].lerp(u / next[p].size(), 0.55 * amount[p])
			at = new; pic = new_pic
		var norm := PackedVector3Array(); norm.resize(at.size())
		for t in range(0, idx.size(), 3):
			var p := id[idx[t]]; var q := id[idx[t + 1]]; var r := id[idx[t + 2]]; var c := (at[r] - at[p]).cross(at[q] - at[p]); norm[p] += c; norm[q] += c; norm[r] += c
		var nn: PackedVector3Array = a[1]; var most := 0.0
		for i in v.size():
			most = maxf(most, v[i].distance_to(at[id[i]])); v[i] = at[id[i]]
			if amount[id[i]] > 0.0: uv[i] = pic[id[i]]
			if amount[id[i]] > 0.0: nn[i] = nn[i].lerp(norm[id[i]].normalized(), amount[id[i]]).normalized()
		a[0] = v; a[1] = nn; a[4] = uv; a[Mesh.ARRAY_TANGENT] = null
		var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_tangents(); var full := st.commit_to_arrays()
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, full); im.generate_lods(60.0, 25.0, [])
		var out := im.get_mesh(); print(body, ": moved at most %.1f cm, saved %d" % [most * 100.0, ResourceSaver.save(out, "res://assets/models/jersey_%s.res" % body, ResourceSaver.FLAG_COMPRESS)]); n.free()
	quit()
