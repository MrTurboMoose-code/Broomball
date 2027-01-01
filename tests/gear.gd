extends SceneTree
## Every shoe, broom and visor close up, on eight teams, to check how they look. Needs a window. Saves shots/gear_*.png
## tests/g.sh gear.gd weights = the same person from 58 to 128 kg instead, shots/weights_*.png
## swap = they put something else on first and then change, goalies = goalies in the same gear
var n := 0
var heavy := "weights" in OS.get_cmdline_user_args()
var figs: Array = []
var cam: Camera3D
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(5, 1.3, 0)}
var kit := [{"shoes": "gripper", "head": "teardrop", "shaft": "aluminum", "face": "visor"}, {"shoes": "flatfoot", "head": "wedge", "shaft": "wood", "face": "none"}, {"shoes": "hightop", "head": "angled", "shaft": "carbon", "face": "shield"},
	{"shoes": "featherlight", "head": "teardrop", "shaft": "wood", "face": "visor"}, {"shoes": "gripper", "head": "wedge", "shaft": "aluminum", "face": "cage", "shoe_c": "#e8e8e8", "trim_c": "#c3202a", "sole_c": "#c9a876"},
	{"shoes": "hightop", "head": "angled", "shaft": "aluminum", "face": "none"}, {"shoes": "flatfoot", "head": "teardrop", "shaft": "carbon", "face": "visor"}, {"shoes": "featherlight", "head": "wedge", "shaft": "wood", "face": "shield"}]


func _initialize() -> void:
	var teams: Array = Teams.load_all()
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.6, 0.66, 0.74)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.55; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-50, 50, 0); s.shadow_enabled = true; s.light_energy = 1.4; root.add_child(s)
	var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(60, 0.02, 60)), Shapes.mat(Color(0.85, 0.89, 0.93), 0.3), Vector3(0, -0.01, 0))
	for k in 8:
		var f := Figure.new(); var t: Dictionary = teams[k]; var who: Dictionary = (t.players[k] as Dictionary).duplicate(true)
		who.gear = kit[k]
		if heavy: who = (teams[0].players[2] as Dictionary).duplicate(true); t = teams[5]; who.height = 180; who.weight = 58 + k * 10; who.body = "m"; who.gear = {"face": "none"}
		f.is_goalie = "goalies" in OS.get_cmdline_user_args()
		if "swap" in OS.get_cmdline_user_args():
			var first := who.duplicate(true); first.gear = kit[(k + 3) % 8]
			f.wear(t, first, [Color(t.shirt as String), Color(t.trim as String)]); root.add_child(f); f.wear(t, who, [Color(t.shirt as String), Color(t.trim as String)], true)
		else: f.wear(t, who, [Color(t.shirt as String), Color(t.trim as String)]); root.add_child(f)
		figs.append(f)
	cam = Camera3D.new(); cam.fov = 30; root.add_child(cam); cam.make_current()
	process_frame.connect(_go)


func _go() -> void:
	n += 1
	for k in 8:
		var d := STILL.duplicate(); d.pos = Vector2(0.0, k * 1.15 - 4.0); d.face = 0.0 if n < 130 else PI * 0.5
		figs[k].pose(d, 1.0 / 60.0)
	var row := func(from: Vector3, to: Vector3, fov: float) -> void: cam.fov = fov; cam.look_at_from_position(from, to)
	if n < 60: row.call(Vector3(9.5, 1.7, 0), Vector3(0, 0.95, 0), 30.0)
	elif n < 75: row.call(Vector3(7.0, 1.9, -2.3), Vector3(0, 1.60, -2.3), 20.0)
	elif n < 90: row.call(Vector3(7.0, 1.9, 2.3), Vector3(0, 1.60, 2.3), 20.0)
	elif n < 130: row.call(Vector3(4.0, 0.9, -2.3), Vector3(0.1, 0.14, -2.3), 20.0 if heavy else 28.0)
	elif n < 190: row.call(Vector3(4.0, 0.7, -2.3), Vector3(0.0, 0.16, -2.3), 28.0)
	for x: Array in [[58, "all"], [73, "faces1"], [88, "faces2"], [125, "feet_front"], [185, "feet_side"]]:
		if n == x[0]: shot(("weights_" if heavy else "gear_") + x[1])
	if n > 190: quit()


func shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % nm)
