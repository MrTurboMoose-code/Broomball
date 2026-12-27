extends SceneTree
## Where every bit of the head's skin sits when you look at the face straight on, so a photo can be laid over it (view/photo_face.gd). Run again after a player model is rebuilt:
## godot --headless --path . -s tools/face_maps.gd      writes assets/look/face_map_<m|f|g>.res and data/face_fit.json
const N := 320                                  # the map covers only the head's part of the skin picture
const PART := Rect2(0.636, 0.176, 0.364, 0.682)
const WIDE := 0.26                              # metres of face in the photo's square
const SKINS := {"m": ["skin_m0", "skin_m1", "skin_m2", "skin_m3"], "f": ["skin_f0", "skin_f1", "skin_f2"], "g": ["skin_m0", "skin_m1", "skin_m2", "skin_m3"]}


func _initialize() -> void:
	var fit := {"_about": "Made by tools/face_maps.gd, don't edit. Where the eyes, nose, mouth, chin and cheeks are on each head (0 to 1 across the photo's square), what the head shapes do to its width and length, and the usual colour of each skin.",
		"part": [PART.position.x, PART.position.y, PART.size.x, PART.size.y], "heads": {}}
	for b: String in ["m", "f", "g"]:
		var s: Node = (load("res://assets/models/player_%s.glb" % b) as PackedScene).instantiate()
		var eyes := (s.find_child("Eyes", true, false) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var eye := Vector3.ZERO; var many := 0
		for v in eyes:
			if v.x > 0.0: eye += v; many += 1
		eye /= many
		var mesh := (s.find_child("Head", true, false) as MeshInstance3D).mesh as ArrayMesh
		var a := mesh.surface_get_arrays(0); var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var mid := Vector2(0.0, eye.y - 0.030)
		var put := func(v: Vector3) -> Vector2: return Vector2(0.5 + (v.x - mid.x) / WIDE, 0.5 - (v.y - mid.y) / WIDE)
		var map := Image.create_empty(N, N, false, Image.FORMAT_RGBAF); var done := PackedByteArray(); done.resize(N * N)
		for t in range(0, tri.size(), 3):
			var i := [tri[t], tri[t + 1], tri[t + 2]]
			var p := i.map(func(k: int) -> Vector2: return (uv[k] - PART.position) / PART.size * N)
			if i.any(func(k: int) -> bool: return not PART.grow(0.002).has_point(uv[k])) or i.any(func(k: int) -> bool: return at[k].z < -0.02): continue
			var area: float = (p[1] - p[0]).cross(p[2] - p[0])
			if absf(area) < 1e-6: continue
			for y in range(maxi(int(minf(p[0].y, minf(p[1].y, p[2].y))) - 1, 0), mini(int(maxf(p[0].y, maxf(p[1].y, p[2].y))) + 2, N)):
				for x in range(maxi(int(minf(p[0].x, minf(p[1].x, p[2].x))) - 1, 0), mini(int(maxf(p[0].x, maxf(p[1].x, p[2].x))) + 2, N)):
					var q := Vector2(x + 0.5, y + 0.5)
					var w1: float = (q - p[0]).cross(p[2] - p[0]) / area; var w2: float = (p[1] - p[0]).cross(q - p[0]) / area; var w0 := 1.0 - w1 - w2
					if minf(w0, minf(w1, w2)) < -0.06: continue
					if done[y * N + x] and minf(w0, minf(w1, w2)) < 0.0: continue
					done[y * N + x] = 1
					var v: Vector3 = at[i[0]] * w0 + at[i[1]] * w1 + at[i[2]] * w2; var n: Vector3 = (nrm[i[0]] * w0 + nrm[i[1]] * w1 + nrm[i[2]] * w2).normalized()
					var f: Vector2 = put.call(v)
					var much := smoothstep(0.02, 0.34, n.z) * smoothstep(0.0, 0.03, v.z) * smoothstep(1.0, 0.90, absf(v.x) / 0.085)
					var e := Vector2((absf(v.x) - eye.x) / 0.0185, (v.y - eye.y - 0.001) / 0.0115).length()      # the lids: a photo's open eyes would be painted on them
					much *= smoothstep(0.75, 1.15, e)
					var u := PART.position + q / N * PART.size
					if u.x > 0.815 and u.x < 0.89 and absf(absf(u.y - 0.5175) - 0.137) < 0.032: much = 0.0      # ears
					map.set_pixel(x, y, Color(f.x, f.y, much, 1.0))
		# bits between the triangles take after their neighbours
		for _k in 3:
			var was := map.duplicate() as Image; var had := done.duplicate()
			for y in range(1, N - 1):
				for x in range(1, N - 1):
					if had[y * N + x]: continue
					for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if had[(y + o.y) * N + x + o.x]: map.set_pixel(x, y, was.get_pixel(x + o.x, y + o.y)); done[y * N + x] = 1; break
		map.convert(Image.FORMAT_RGBAH); ResourceSaver.save(map, "res://assets/look/face_map_%s.res" % b, ResourceSaver.FLAG_COMPRESS)
		# where things are
		var seen := func(u: Vector2) -> Vector2:
			var c := map.get_pixelv(Vector2i((u - PART.position) / PART.size * N)); return Vector2(c.r, c.g)
		var mouth := [seen.call(Vector2(0.908, 0.4965)), seen.call(Vector2(0.908, 0.5385))]
		mouth.sort_custom(func(m1: Vector2, m2: Vector2) -> bool: return m1.x < m2.x)
		var tip := -1; var chin := -1; var mouth_y: float = mid.y - (mouth[0].y - 0.5) * WIDE
		for k in at.size():
			if absf(at[k].x) > 0.006: continue
			if at[k].y < eye.y and at[k].y > mouth_y and (tip < 0 or at[k].z > at[tip].z): tip = k
		for k in at.size():                          # the lowest bit of the front that still faces ahead more than down
			if absf(at[k].x) < 0.008 and at[k].y < mouth_y - 0.02 and at[k].y > mouth_y - 0.052 and at[k].z > at[tip].z - 0.055 and nrm[k].y > -0.75 and nrm[k].z > 0.2 and (chin < 0 or at[k].y < at[chin].y): chin = k
		var cheek := -1
		for k in at.size():
			if absf(at[k].y - at[tip].y) < 0.006 and nrm[k].z > 0.12 and at[k].z > 0.02 and at[k].x < 0.084 and (cheek < 0 or at[k].x > at[cheek].x): cheek = k
		var spots := {"eye_l": put.call(Vector3(-eye.x, eye.y, 0)), "eye_r": put.call(eye), "nose": put.call(at[tip]), "mouth_l": mouth[0], "mouth_r": mouth[1], "chin": put.call(at[chin]), "cheek_l": put.call(at[cheek] * Vector3(-1, 1, 1)), "cheek_r": put.call(at[cheek])}
		var shapes := {}
		for nm: String in ["square", "long"]:
			var d: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[_shape(mesh, nm)][Mesh.ARRAY_VERTEX]
			var rel := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
			var off := func(k: int) -> Vector3: return d[k] if rel else d[k] - at[k]
			var most := 0.0; var wide := 0.0
			for k in at.size():
				most = maxf(most, (off.call(k) as Vector3).length())
				if absf(at[k].y - (at[chin].y + mouth_y) * 0.5) < 0.012 and nrm[k].z > 0.1: wide = maxf(wide, off.call(k).x)
			print("   ", nm, " moves up to ", most, ", jaw wider by ", wide, " rel ", rel)
			shapes[nm] = [snappedf(2.0 * off.call(cheek).x / WIDE, 0.0001), snappedf(-off.call(chin).y / WIDE, 0.0001)]
		var tones := []
		for f: String in SKINS[b]:
			var im := (load("res://assets/look/%s.jpg" % f) as Texture2D).get_image()
			if im.is_compressed(): im.decompress()
			var sum := Vector3.ZERO; var n := 0
			for y in N:
				for x in N:
					var c := map.get_pixel(x, y)
					if c.b > 0.9 and absf(absf(c.r - 0.5) - 0.16) < 0.04 and absf(c.g - spots.nose.y) < 0.05:
						var o := im.get_pixelv(Vector2i((PART.position + Vector2(x, y) / N * PART.size) * Vector2(im.get_size()))).srgb_to_linear(); sum += Vector3(o.r, o.g, o.b); n += 1
			sum /= maxi(n, 1); tones.append([snappedf(sum.x, 0.001), snappedf(sum.y, 0.001), snappedf(sum.z, 0.001)])
		print("chin at ", at[chin], " tip ", at[tip])
		var said := {}
		for k: String in spots: said[k] = [snappedf(spots[k].x, 0.0001), snappedf(spots[k].y, 0.0001)]
		fit.heads[b] = {"spots": said, "shapes": shapes, "skins": tones}
		print(b, " ", said, "  ", shapes, "  ", tones)
		var show := Image.create_empty(N, N, false, Image.FORMAT_RGB8)
		for y in N:
			for x in N: var c := map.get_pixel(x, y); show.set_pixel(x, y, Color(c.r * c.b, c.g * c.b, c.b))
		show.save_png("res://shots/face_map_%s.png" % b); s.free()
	var o := FileAccess.open("res://data/face_fit.json", FileAccess.WRITE); o.store_string(JSON.stringify(fit, "  ") + "\n"); quit()


func _shape(m: ArrayMesh, nm: String) -> int:
	for k in m.get_blend_shape_count():
		if str(m.get_blend_shape_name(k)) == nm: return k
	return -1
