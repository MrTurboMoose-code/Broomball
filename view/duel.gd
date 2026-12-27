class_name Duel
extends SubViewportContainer
## Figures beside the menu: both teams when you're picking, or the player or team you're making. Drag to turn them.

var _view: SubViewport
var _them: Array[Figure] = []
var _t := 0.0
var _cam: Camera3D
var _mode := "teams"
var _focus := "whole"
var _spin := 0.0
var _crest: Logo
var _from := Vector3(0, 1.35, 5.0)
var _to := Vector3(0, 0.98, 0)


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blend := CanvasItemMaterial.new()                      # without this the see-through edges get a dark outline
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = blend
	var light: Dictionary = Figure.looks().preview
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://assets/arena/around.hdr")
	sky.sky_material = pano
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = light.ambient
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"      # the OpenGL fallback: darker, and dark things go solid black
	env.tonemap_exposure = light.exposure * (1.25 if gl else 1.0)
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	env.ssao_radius = 0.35
	env.ssao_intensity = 3.0
	env.ssao_light_affect = 0.35
	env.adjustment_enabled = true
	env.adjustment_contrast = light.contrast if not gl else 1.0      # (under 1 lights up the empty part too)
	env.adjustment_saturation = light.saturation
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	for l: Array in [[Vector3(-48, 66, 0), light.key, Color(1, 0.97, 0.92)], [Vector3(-24, 205, 0), light.rim, Color(0.75, 0.86, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		d.shadow_enabled = true
		d.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		d.directional_shadow_max_distance = 9.0
		_view.add_child(d)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_view.add_child(_cam)
	_cam.look_at_from_position(_from, _to)
	_crest = Logo.new()
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crest)
	_crest.visible = false


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_spin += e.relative.x * 0.011


func _clear(now: String, how_many: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE if now == "teams" else Control.MOUSE_FILTER_STOP
	offset_top = 40 if now == "teams" else 0
	offset_bottom = -90 if now == "teams" else 0
	_crest.visible = false
	if now != _mode or _them.size() != how_many:
		_spin = 0.0
		for f in _them:
			f.queue_free()
		_them.clear()
	_mode = now


## One player, with the camera on what's being changed: whole, broom, feet, head or face.
func show_one(team: Dictionary, who: Dictionary, colours: Array, focus: String, goalie: bool) -> void:
	_clear("goalie" if goalie else "one", 1)
	if focus != _focus:
		_spin = 0.0
	_focus = focus
	if _them.is_empty():
		var f := Figure.new()
		f.is_goalie = goalie
		_them.append(f)
		f.wear(team, who.duplicate(true), colours)
		_view.add_child(f)
	else:
		_them[0].wear(team, who.duplicate(true), colours, true)


## A team's uniform from the front and the back, or the logo on its own.
func show_kit(team: Dictionary, colours: Array, logo: bool) -> void:
	_clear("kit", 2)
	_focus = "whole"
	for k in 2:
		if _them.size() <= k:
			_them.append(Figure.new())
			_them[k].wear(team, team.players[k * 3], colours)
			_view.add_child(_them[k])
		else:
			_them[k].wear(team, (team.players[k * 3] as Dictionary).duplicate(true), colours, true)
	_crest.visible = logo
	for f in _them:
		f.visible = not logo
	_crest.show_logo(team.look.logo, team.short)


func hide_second() -> void:
	_them[-1].visible = false


func show_teams(looks: Array, home: Dictionary, away: Dictionary) -> void:
	_clear("new", 0)
	_clear("teams", 2)
	_focus = "whole"
	for s in 2:
		var f := Figure.new()
		var team: Dictionary = home if s == 0 else away
		f.wear(team, team.players[0], looks[s])
		_view.add_child(f)
		_them.append(f)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	_crest.size = Vector2.ONE * minf(size.x, size.y) * 0.72
	_crest.position = (size - _crest.size) * 0.5
	var from := Vector3(0, 1.35, 5.0)
	var to := Vector3(0, 0.98, 0)
	match _focus:
		"head":
			from = Vector3(0.0, 1.72, 1.75)
			to = Vector3(0.0, 1.60, 0.1)
		"face":                                                # straight on, for lining up a photo
			to = Vector3(0.0, 1.62, 0.1)
			if not _them.is_empty() and _them[0]._sk:         # a goalie crouches
				to = _them[0].head_at() + Vector3(0.0, 0.08, 0.0)
			from = to + Vector3(0.0, 0.08, 1.15)
		"feet":
			from = Vector3(-0.05, 0.62, 1.75)
			to = Vector3(-0.05, 0.12, 0.0)
		"broom":
			if not _them.is_empty() and _them[0]._head:
				var h := _them[0]._head.global_position
				to = h.lerp(Vector3(0, 0.95, 0), 0.32)
				from = to + Vector3(0, 0.35, 2.0)
	var glide := 1.0 - exp(-dt * 6.0)
	_from = _from.lerp(from, glide)
	_to = _to.lerp(to, glide)
	_cam.look_at_from_position(_from, _to)
	for s in _them.size():
		var side := -1.0 if s == 0 else 1.0
		var turn := 0.62 if s == 0 else PI - 0.62                  # half turned to the camera, so the crest shows
		if _mode != "teams":
			turn = ((0.30 if _focus == "feet" else 1.1) if s == 0 else -1.75) + _spin
			if _focus == "face":
				turn = PI * 0.5 + _spin
			if _focus == "broom" and _them[s].person.get("shoots", "R") == "L":      # round the other way, so the body isn't cut off
				turn = PI - 1.1 + _spin
		_them[s].pose({"pos": Vector2(side * 0.78 if _them.size() > 1 else 0.0, 0.0), "face": turn + sin(_t * 0.5 + s) * (0.10 if _focus == "whole" else 0.03), "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0,
			"delay": 0.0, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(4.0, 1.4, side * 1.2) if _focus != "face" else Vector3(4.0, 1.66, 0.0)}, dt)
