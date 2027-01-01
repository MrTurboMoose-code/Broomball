class_name GoalLamp
extends Node3D
## The red lamps on top of the glass behind one goal. They flash in turn when the ball goes in, and light up the ice and the netting.

static var num: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json")).lamp
var _domes: Array[StandardMaterial3D] = []
var _halos: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _faded := 0.0
var _t := 0.0                            # how long it still goes


func _init(s: float) -> void:
	position = Vector3(s * (Rink.HALF_LEN + 0.12), Rink.GLASS_TOP, 0)
	var dark := Shapes.mat(Color(0.05, 0.05, 0.06), 0.5)
	var box := BoxMesh.new()
	box.size = Vector3(0.26, 0.12, 1.5)
	Shapes.add(self, box, dark, Vector3(0, 0.08, 0))
	var post := BoxMesh.new()
	post.size = Vector3(0.05, 0.5, 0.05)
	for z: float in [-0.6, 0.6]:                              # what holds it on the glass
		Shapes.add(self, post, dark, Vector3(s * 0.07, -0.2, z))
	var dome := CylinderMesh.new()
	dome.top_radius = 0.13
	dome.bottom_radius = 0.17
	dome.height = 0.32
	var cap := SphereMesh.new()
	cap.radius = 0.13
	cap.height = 0.2
	var halo := QuadMesh.new()
	halo.size = Vector2(3.6, 3.6)
	for z: float in [-0.48, 0.48]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.01, 0.01)
		m.roughness = 0.15
		m.emission_enabled = true
		m.emission = Color(1.0, 0.05, 0.02)
		Shapes.add(self, dome, m, Vector3(0, 0.30, z))
		Shapes.add(self, cap, m, Vector3(0, 0.46, z))
		_domes.append(m)
		var g := StandardMaterial3D.new()
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		g.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		g.albedo_texture = _glow_picture()
		_halos.append(Shapes.add(self, halo, g, Vector3(-s * 0.2, 0.36, z)))
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.06, 0.03)
	_light.omni_range = 14.0
	_light.position = Vector3(-s * 1.2, 0.5, 0)
	add_child(_light)
	show_it()


## In front of the ball: mostly gone. 0 = as usual.
func fade(much: float) -> void:
	if much != _faded:
		_faded = much
		for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			mi.transparency = much * 0.85


func start() -> void:
	_t = num.seconds


func state() -> float:
	return _t


func put(left: float) -> void:
	_t = left
	show_it()


func step(dt: float) -> void:
	_t = maxf(_t - dt, 0.0)


func show_it() -> void:
	var most := 0.0
	for k in 2:                                              # one, then the other, like a lamp going round
		var on := 0.0
		if _t > 0.0:
			var turn := cos((float(num.seconds) - _t) * TAU * float(num.beats) * 0.5 + k * PI)
			on = (0.18 + 0.82 * smoothstep(0.0, 0.8, turn)) * minf(_t * 3.0, 1.0)
		_domes[k].emission_energy_multiplier = 0.05 + 7.0 * on
		_halos[k].visible = on > 0.0
		(_halos[k].material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.10, 0.05, on * 0.85)
		most = maxf(most, on)
	_light.visible = most > 0.0
	_light.light_energy = float(num.bright) * most


static var _glow: GradientTexture2D

static func _glow_picture() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.08, 0.3, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 128
		_glow.height = 128
	return _glow
