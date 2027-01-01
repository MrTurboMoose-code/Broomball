class_name Corn
extends RefCounted
## The head of a corn broom, the way they were before broomball brooms: straw tied under the handle, cut short, and the end wrapped in tape. Made here, not in Blender.
## Same place and size as the heads in gear.glb: up is toward the hands.

static var _mesh: ArrayMesh
static var _mat: StandardMaterial3D
const ROUND := 72
## Height, half as wide, half as thick, and what's there: 0 straw, 1 string, 2 tape
const RINGS := [[0.135, 0.016, 0.016, 1], [0.110, 0.021, 0.019, 1], [0.098, 0.024, 0.020, 0], [0.070, 0.042, 0.026, 0], [0.052, 0.050, 0.028, 1], [0.046, 0.051, 0.028, 0], [0.020, 0.060, 0.030, 0],
	[0.012, 0.062, 0.030, 1], [0.006, 0.063, 0.031, 0], [-0.020, 0.069, 0.031, 0], [-0.034, 0.072, 0.032, 2], [-0.060, 0.074, 0.032, 2], [-0.062, 0.073, 0.031, 2], [-0.088, 0.075, 0.032, 2], [-0.090, 0.074, 0.031, 2], [-0.112, 0.073, 0.031, 2], [-0.120, 0.066, 0.026, 2], [-0.121, 0.0, 0.0, 2]]


static func head() -> MeshInstance3D:
	if _mesh == null:
		_make()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	return mi


static func look() -> StandardMaterial3D:
	return _mat


static func _make() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var straw: Array[float] = []                     # every stalk its own shade and how far it sticks out
	for k in ROUND:
		straw.append(rng.randf())
	for n in RINGS.size():
		var r: Array = RINGS[n]
		for k in ROUND + 1:
			var a := TAU * k / ROUND
			var own := straw[k % ROUND]
			var out := 1.0 + (0.10 * own - 0.05 if r[3] == 0 else 0.02 * own)
			var c := Color(0.80, 0.63, 0.30).lerp(Color(0.56, 0.40, 0.16), own)
			if r[3] == 1:
				c = Color(0.50, 0.07, 0.06)
			elif r[3] == 2:
				c = Color(0.86, 0.85, 0.80).darkened(0.14 * own + (0.22 if n in [12, 14] else 0.0))      # dirty white, darker where one turn goes over the last
			st.set_color(c.srgb_to_linear())
			st.set_uv(Vector2(float(k) / ROUND, r[0]))
			st.add_vertex(Vector3(cos(a) * r[1] * out, r[0], sin(a) * r[2] * out))
	for n in RINGS.size() - 1:
		for k in ROUND:
			var i := n * (ROUND + 1) + k
			for v: int in [i, i + 1, i + ROUND + 1, i + 1, i + ROUND + 2, i + ROUND + 1]:
				st.add_index(v)
	st.generate_normals()
	_mesh = st.commit()
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.9
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
