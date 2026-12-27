class_name Hats
extends Node3D
## A hat trick: the crowd throws their hats on the ice. Only the picture, but the same for everyone online. They lie there until the next face-off.

static var num: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json")).hats
const KINDS := ["Toque", "Cap", "Cowboy"]
var seats: Array[Vector3] = []           # where people sit, for who throws
var t := -1.0                            # seconds since the goal; below 0: none thrown
var _hats: Array[Dictionary] = []
var _sets: Array[MultiMeshInstance3D] = []
var _down := false                       # all of them are lying still


func _init() -> void:
	name = "Hats"
	visible = false


## who: where the scorer is. seed: the same on every screen. share: fewer of them on slower machines.
func throw(who: Vector2, roll: int, share := 1.0) -> void:
	clear()
	if seats.is_empty():
		return
	if _sets.is_empty():
		_make()
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var rests: Array = []
	for k in KINDS.size():
		rests.append(_rests(_sets[k].multimesh.mesh))
	var counts := [0, 0, 0]
	for n in int(float(num.many) * share):
		var k := 0 if rng.randf() < 0.5 else (1 if rng.randf() < 0.75 else 2)
		var from := seats[rng.randi() % seats.size()] + Vector3(0, 1.5, 0)
		var to := who + Vector2.from_angle(rng.randf() * TAU) * float(num.spread) * sqrt(rng.randf_range(0.03, 1.0)) + Vector2(from.x - who.x, from.z - who.y) * rng.randf_range(0.0, 0.25)
		var over := Rink.edge(to) + 0.5
		if over > 0.0:
			to -= Rink.edge_normal(to) * over
		var rest: Array = rests[k][rng.randi() % (rests[k] as Array).size()]
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * (rest[0] as Basis)
		var goes := Vector2(from.x, from.z).distance_to(to)
		var tint := Color(num.colours[rng.randi() % (num.colours as Array).size()] as String) if k != 2 else Color(num.cowboy[rng.randi() % (num.cowboy as Array).size()] as String)
		_hats.append({"k": k, "i": counts[k], "at": float(num.wait) + rng.randf() * float(num.over), "from": from, "to": to, "rest": turn, "lift": rest[1], "takes": 1.0 + goes * 0.05, "high": _over_glass(from, to),
			"axis": Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1), rng.randf_range(-1, 1)).normalized(), "spin": rng.randf_range(4.0, 13.0) * (1.0 if rng.randf() < 0.5 else -1.0), "slide": rng.randf_range(0.1, 0.8), "col": tint, "pushed": Vector2.ZERO})
		counts[k] += 1
	for k in KINDS.size():
		var mm := _sets[k].multimesh
		mm.instance_count = counts[k]
		for i in counts[k]:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -50, 0)))
	for h in _hats:
		_sets[h.k].multimesh.set_instance_color(h.i, h.col)
	t = 0.0
	_down = false


func clear() -> void:
	t = -1.0
	_hats.clear()
	visible = false


## One tick. feet: where everyone on the ice is, so nobody stands in a hat.
func step(dt: float, feet: Array[Vector2]) -> void:
	if t < 0.0:
		return
	t += dt
	for h in _hats:
		if t < h.at + h.takes:
			continue
		var at := _spot(h, 9.0) as Vector2
		for f in feet:
			var off := at - f
			if off.length_squared() < 0.12:
				h.pushed += (off.normalized() if off.length() > 0.02 else Vector2.RIGHT) * minf(0.35 - off.length(), 3.0 * dt)
				_down = false


func _process(_dt: float) -> void:
	if t < 0.0 or not visible or _down:
		return
	_down = true
	for h in _hats:
		var on := (t - float(h.at)) / float(h.takes)
		if on <= 0.0:
			_down = false
			continue
		var past := maxf(t - float(h.at) - float(h.takes), 0.0)
		_down = _down and past > 2.0
		var where := _spot(h, past)
		var u := minf(on, 1.0)
		var y := lerpf((h.from as Vector3).y, h.lift, u) + 4.0 * float(h.high) * u * (1.0 - u) + absf(sin(minf(past / 0.28, 1.0) * PI)) * 0.09
		var turn := (h.rest as Basis) * Basis(h.axis as Vector3, float(h.spin) * (1.0 - u))
		if past > 0.0:
			turn = Basis(Vector3.UP, float(h.spin) * 0.10 * (1.0 - exp(-past * 3.0))) * turn
		_sets[h.k].multimesh.set_instance_transform(h.i, Transform3D(turn, Vector3(where.x, y, where.y)))


## Over the ice, so long after it came down (0 = still on its way).
func _spot(h: Dictionary, past: float) -> Vector2:
	var from := Vector2(h.from.x, h.from.z)
	var to: Vector2 = h.to
	var u := clampf((t - float(h.at)) / float(h.takes), 0.0, 1.0)
	var at := from.lerp(to, u) + (to - from).normalized() * float(h.slide) * (1.0 - exp(-past * 3.0)) + (h.pushed as Vector2)
	var over := Rink.edge(at) + 0.2
	return at - Rink.edge_normal(at) * over if u >= 1.0 and over > 0.0 else at


## How high it has to go to clear the glass on the way.
func _over_glass(from: Vector3, to: Vector2) -> float:
	var high := 1.2
	for n in range(1, 40):
		var u := n / 40.0
		var at := Vector2(from.x, from.z).lerp(to, u)
		if Rink.edge(at) < -0.3:
			break
		high = maxf(high, (Rink.GLASS_TOP + 0.35 - lerpf(from.y, 0.0, u)) / (4.0 * u * (1.0 - u)) if Rink.edge(at) < 0.8 else 0.0)
	return minf(high, 5.0)


func _make() -> void:
	var all := (load("res://assets/models/hats.glb") as PackedScene).instantiate()
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = 0.95
	look.metallic_specular = 0.2
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k: String in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = (all.find_child(k, true, false) as MeshInstance3D).mesh
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = look
		mi.custom_aabb = AABB(Vector3(-40, 0, -24), Vector3(80, 12, 48))
		add_child(mi)
		_sets.append(mi)
	all.free()


## The ways a hat can come to rest, with how far its middle is off the ice: on its opening mostly, upside down, or on its side.
static func _rests(mesh: Mesh) -> Array:
	var pts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var out := []
	for a: float in [0.0, 0.0, 0.06, PI, PI * 0.56]:
		var b := Basis(Vector3.RIGHT, a)
		var low := 9.0
		for p in pts:
			low = minf(low, (b * p).y)
		out.append([b, 0.004 - low])
	return out
