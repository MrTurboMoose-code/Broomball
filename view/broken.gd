class_name Broken
extends Node3D
## A ball that has split, in one of five ways: the pieces flying apart, bouncing and sliding to a stop.

const R := 0.088                        # the ball as drawn, and how thick its wall is
const WALL := 0.020
const WAYS := ["halves", "chips", "thirds", "shattered", "hinge"]

var held := false                       # a replay is moving them
var way := ""                           # how it broke this time
var _all := {}                          # every piece there is: name -> node
var _bits: Array[Node3D] = []           # the ones it broke into
var _vel: Array[Vector3] = []
var _spin: Array[Vector3] = []
var _paint := [[], []]                 # what the shells are painted with: outside, inside


func _ready() -> void:
	var gear := (load("res://assets/models/gear.glb") as PackedScene).instantiate()
	for nm: String in ["BallHalf_a", "BallHalf_b"]:
		var mi: MeshInstance3D = gear.find_child(nm, true, false)
		mi.get_parent().remove_child(mi)
		mi.owner = null
		mi.material_override = Figure.shader_mat("tint", {"rough": 0.45, "bump": 0.0})
		mi.scale = Vector3.ONE * 1.25
		mi.position = Vector3.ZERO
		_piece(nm, mi)
	gear.free()
	for k in 3:
		_piece("third%d" % k, _shell(TAU / 3.0 * k, TAU / 3.0 * (k + 1) - 0.05, -PI * 0.5, PI * 0.5))
	for k in 2:
		_piece("quarter%d" % k, _shell(PI * 0.5 * k, PI * 0.5 * (k + 1) - 0.06, -PI * 0.5, PI * 0.5))
	for k in 5:
		_piece("chip%d" % k, _shell(0.0, 0.5 + 0.12 * k, -0.25 - 0.05 * k, 0.30))
	visible = false


## The colours of the ball that broke (data/looks.json).
func paint(out: Color, dark: Color) -> void:
	for nm: String in ["BallHalf_a", "BallHalf_b"]:
		var m: ShaderMaterial = (_all[nm].get_child(0) as MeshInstance3D).material_override
		m.set_shader_parameter("paint", out)
		m.set_shader_parameter("base", dark)
	for k in 2:
		for m: StandardMaterial3D in _paint[k]:
			m.albedo_color = out if k == 0 else dark


func _piece(nm: String, mi: MeshInstance3D) -> void:
	var hold := Node3D.new()
	hold.add_child(mi)
	hold.visible = false
	add_child(hold)
	_all[nm] = hold


## A bit of the ball's wall, from one meridian to another and between two heights (angles). Ball colour outside, dark inside and along the break.
func _shell(from: float, to: float, low: float, high: float) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var mid := Vector3.ZERO
	if to - from < 1.2:                                # chips turn about themselves, not about the middle of the ball
		mid = _at((from + to) * 0.5, (low + high) * 0.5, R - WALL * 0.5)
	var n := maxi(ceili((to - from) / 0.25), 2)
	var m := maxi(ceili((high - low) / 0.25), 2)
	for inside in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r := R - WALL * inside
		for i in n:
			for j in m:
				var a := [lerpf(from, to, i / float(n)), lerpf(from, to, (i + 1) / float(n))]
				var b := [lerpf(low, high, j / float(m)), lerpf(low, high, (j + 1) / float(m))]
				_quad(st, _at(a[0], b[0], r) - mid, _at(a[1], b[0], r) - mid, _at(a[1], b[1], r) - mid, _at(a[0], b[1], r) - mid)
		if inside:                                     # and the broken edges
			for j in m:
				for a: float in [from, to]:
					var b0 := lerpf(low, high, j / float(m))
					var b1 := lerpf(low, high, (j + 1) / float(m))
					_quad(st, _at(a, b0, R) - mid, _at(a, b0, r) - mid, _at(a, b1, r) - mid, _at(a, b1, R) - mid)
			for i in n:
				for b: float in [low, high]:
					var a0 := lerpf(from, to, i / float(n))
					var a1 := lerpf(from, to, (i + 1) / float(n))
					_quad(st, _at(a0, b, R) - mid, _at(a0, b, r) - mid, _at(a1, b, r) - mid, _at(a1, b, R) - mid)
		st.generate_normals()
		st.commit(mesh)
		var mat := StandardMaterial3D.new()
		_paint[inside].append(mat)
		mat.roughness = 0.45 if inside == 0 else 0.8
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(inside, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


static func _at(lon: float, lat: float, r: float) -> Vector3:
	return Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon)) * r


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, c, b, a, d, c]:
		st.add_vertex(v)


## how: one of WAYS, or "" for any but the last one.
func split(at: Vector3, going: Vector3, how := "") -> void:
	visible = true
	var others := WAYS.filter(func(w: String) -> bool: return w != way)
	way = how if how != "" else others[randi() % others.size()]
	var names: Array = {"halves": ["BallHalf_a", "BallHalf_b"], "chips": ["BallHalf_a", "BallHalf_b", "chip0", "chip1", "chip2"], "thirds": ["third0", "third1", "third2"],
		"shattered": ["BallHalf_a", "quarter0", "quarter1", "chip0", "chip1", "chip3", "chip4"], "hinge": ["BallHalf_a", "BallHalf_b"]}[way]
	for nm: String in _all:
		_all[nm].visible = nm in names
	_bits.clear(); _vel.clear(); _spin.clear()
	var fast := clampf(going.length() / 20.0, 0.35, 1.3)
	var ahead := Vector3(going.x, 0, going.z).normalized() if going.length() > 0.5 else Vector3.RIGHT
	var turn := randf() * TAU
	var tumble := Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
	var off := ahead * randf_range(2.0, 5.0) * fast + Vector3.UP * randf_range(1.2, 3.0)
	for k in names.size():
		var chip: bool = (names[k] as String).begins_with("chip")
		var out := Vector3(cos(turn + TAU * k / names.size()), 0, sin(turn + TAU * k / names.size()))
		_bits.append(_all[names[k]])
		_bits[k].position = at + out * 0.05
		_bits[k].rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		if way == "hinge":                                     # cracked open, still hanging together by the skin: they go as one
			_bits[k].basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.55 if k == 0 else -0.55)
			_bits[k].position = at + Vector3(0, 0, 0.055 if k == 0 else -0.055).rotated(Vector3.UP, turn)
			_vel.append(off)
			_spin.append(tumble * 0.35)
			continue
		_vel.append(ahead * randf_range(1.0, 6.5) * fast + out * (randf_range(1.0, 3.4) if not chip else randf_range(2.0, 5.5)) + Vector3.UP * (randf_range(0.8, 3.8) if not chip else randf_range(1.5, 5.0)))
		_spin.append(Vector3(randf_range(-14, 14), randf_range(-9, 9), randf_range(-14, 14)) * (2.0 if chip else 1.0))


## Where the pieces are, for a replay. Nothing if the ball is whole.
func where() -> Array:
	return _bits.map(func(b: Node3D) -> Transform3D: return b.transform) if visible else []


func put(one: Array, two: Array, a: float) -> void:
	for k in mini(_bits.size(), mini(one.size(), two.size())):
		_bits[k].transform = (one[k] as Transform3D).interpolate_with(two[k], a)


func _process(dt: float) -> void:
	if not visible or held:
		return
	if way == "hinge":
		_as_one(dt)
		return
	for k in _bits.size():
		var b := _bits[k]
		_fly(k, dt)
		b.rotation += _spin[k] * dt


func _fly(k: int, dt: float) -> void:
	var b := _bits[k]
	_vel[k].y -= 9.8 * dt
	b.position += _vel[k] * dt
	if b.position.y < 0.045:
		b.position.y = 0.045
		_vel[k].y = absf(_vel[k].y) * 0.32 if _vel[k].y < -0.7 else 0.0
		_vel[k].x *= exp(-dt * 2.2)
		_vel[k].z *= exp(-dt * 2.2)
		_spin[k] *= exp(-dt * 5.0)
	if Rink.edge(Vector2(b.position.x, b.position.z)) > -0.1:           # it stays inside the boards
		_vel[k].x *= -0.4
		_vel[k].z *= -0.4
		b.position += _vel[k] * dt * 2.0


## The two halves joined along one edge: the first one flies, the other goes with it.
func _as_one(dt: float) -> void:
	var gap := _bits[0].transform.affine_inverse() * _bits[1].transform
	_fly(0, dt)
	var turn := _spin[0]
	if turn.length() > 0.01:
		_bits[0].basis = Basis(turn.normalized(), turn.length() * dt) * _bits[0].basis
	var lean := _bits[0].basis * gap.origin
	var level := Vector3(lean.x, 0, lean.z)
	if _bits[0].position.y < 0.16 and level.length() > 0.001 and lean.angle_to(level) > 0.02:      # it doesn't stay up on one half: over it goes
		_bits[0].basis = Basis(lean.cross(level).normalized(), minf(dt * 5.0, lean.angle_to(level))) * _bits[0].basis
	_bits[1].transform = _bits[0].transform * gap
	if _bits[1].position.y < 0.045:                                     # the lower one touches the ice first
		var up := 0.045 - _bits[1].position.y
		_bits[0].position.y += up
		_bits[1].position.y += up
