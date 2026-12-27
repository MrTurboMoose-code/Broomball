class_name Shapes
extends RefCounted
## Small helpers for building plain shapes.


static func mat(c: Color, rough := 0.8, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func add(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 14
	c.rings = 4
	return c


static func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return s


static func rod(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	return c


## A flat ring or disc lying on the ice.
static func disc(inner: float, outer: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var steps := 28
	for i in steps:
		var a := TAU * i / steps
		var b := TAU * (i + 1) / steps
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		for v: Vector3 in [da * inner, da * outer, db * outer, da * inner, db * outer, db * inner]:
			st.add_vertex(v)
	return st.commit()


## A cylinder stretched between two points.
static func span(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := maxf(d.length(), 0.001)
	var y := d / l
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	mi.transform = Transform3D(Basis(x, y * l, x.cross(y)), (a + b) * 0.5)


## A smooth body part: a stack of ovals. Each ring is [height, half-depth (x), half-width (z), colour, forward shift].
## Two rings at the same height with different colours give a clean stripe.
static func loft(rings: Array, sides := 18) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings.size():
		var g: Array = rings[r]
		# slope of the side here, for the shading
		var lo: Array = rings[maxi(r - 1, 0)]
		var hi: Array = rings[mini(r + 1, rings.size() - 1)]
		var dy: float = maxf(hi[0] - lo[0], 0.001)
		var slope: float = ((hi[1] + hi[2]) - (lo[1] + lo[2])) * 0.5 / dy
		for s in sides + 1:
			var a := TAU * s / sides
			st.set_color(g[3])
			st.set_normal(Vector3(cos(a) / maxf(g[1], 0.01), 0, sin(a) / maxf(g[2], 0.01)).normalized() * 1.0 + Vector3(0, -clampf(slope, -4.0, 4.0), 0))
			st.add_vertex(Vector3(cos(a) * g[1] + (g[4] if g.size() > 4 else 0.0), g[0], sin(a) * g[2]))
	for r in rings.size() - 1:
		for s in sides:
			var a := r * (sides + 1) + s
			var b := a + sides + 1
			for k: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(k)
	return st.commit()


static func painted(rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true                 # same colours on Vulkan and OpenGL
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Many thin bars in one mesh.
static func bars(list: Array, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 1
	var mi := MeshInstance3D.new()
	for b: Array in list:
		span(mi, b[0], b[1])
		st.append_from(c, 0, mi.transform)
	mi.free()
	return st.commit()


## A soft dark patch on the ice under something.
static func blob(parent: Node3D, width: float, dark: float) -> MeshInstance3D:
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * width
	var mi := add(parent, p, Figure.shader_mat("blob", {"dark": dark}))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
