extends SceneTree
## A line-up of people in different poses, close up, to check how they look. Needs a window. Saves shots/look_*.png
var n := 0
var figs: Array = []
var cam: Camera3D
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO}
var cases := [
	[{"look": Vector3(5, 0, 1)}, 86, "Erin Dueck", "RCR"], [{"vel": Vector2(6.8, 0)}, 10, "Scott Fehr", "RCR"], [{"has": true, "ball": Vector3(0.85, 0.07, 0.3), "vel": Vector2(3, 0)}, 7, "Wade Toews", "WHI"],
	[{"windup": 0.6}, 21, "Darcy Cole", "THR"], [{"windup": 0.7, "golf": true}, 44, "Carla Penner", "PEL"], [{"st": 2}, 33, "Ross Nault", "GOP"], [{"st": 4, "ball": Vector3(0.5, 0.07, 1.5)}, 15, "Kurt Cole", "NOR"],
	[{"cheer": 1.0}, 9, "Amy Fehr", "BUF"], [{"limb": Vector2(0.4, 0.2)}, 1, "Grant Dueck", "ELV"], [{"vel": Vector2(0, 3)}, 28, "Neil Cole", "THR"], [{"hands": [Vector3(0.1, 0.9, -0.26), Vector3(0.05, 1.95, 0.25)]}, 3, "", ""]]


var hard := [
	[{"st": 2}, 33, "Ross Nault", "GOP"], [{"st": 2, "ball": Vector3(1.9, 0.07, 0.1), "has": true}, 10, "Erin Fehr", "RCR"], [{"st": 4, "ball": Vector3(0.5, 0.07, 1.5)}, 15, "Kurt Cole", "NOR"], [{"st": 4, "side": -1.0, "ball": Vector3(0.5, 0.07, -1.5)}, 12, "Kurt Cole", "THR"],
	[{"vel": Vector2(7, 0)}, 9, "Amy Fehr", "BUF"], [{"vel": Vector2(7, 0), "has": true, "ball": Vector3(0.95, 0.07, 0.3)}, 21, "Darcy Cole", "THR"], [{"windup": 0.4, "golf": true}, 44, "Carla Penner", "PEL"], [{"swing": "full", "age": 0.3, "delay": 0.1}, 7, "Wade Toews", "WHI"],
	[{"high": Vector3(0.4, 2.1, 0.1)}, 8, "Neil Cole", "ELV"], [{"st": 1, "vel": Vector2(3, 0)}, 28, "Neil Cole", "GOP"], [{"swing": "kick", "age": 0.13}, 14, "Scott Cole", "RCR"], [{"hit": true, "vel": Vector2(5, 0)}, 6, "Grant Cole", "NOR"]]


## Goalies: ready, relaxed, knees, leg out, dive each way, covering, blocker save, broom save, throwing it out.
var keep := [
	[{"look": Vector3(6, 0, 0)}, 1, "Grant Dueck", "ELV"], [{"look": Vector3(40, 0, 0)}, 1, "Grant Dueck", "RCR"], [{"look": Vector3(4, 0, 0), "keep": {"st": 1, "way": 0.0}}, 1, "Grant Dueck", "THR"], [{"look": Vector3(4, 0, 1), "keep": {"st": 1, "way": 1.0}}, 1, "Grant Dueck", "PEL"],
	[{"look": Vector3(4, 0, 1), "keep": {"st": 2, "way": 1.0}}, 1, "Grant Dueck", "BUF"], [{"look": Vector3(4, 0, -1), "keep": {"st": 2, "way": -1.0}}, 1, "Grant Dueck", "NOR"], [{"look": Vector3(0.5, 0, 0), "keep": {"st": 3, "way": 0.0, "grab": Vector3(0.42, 0.09, 0)}}, 1, "Grant Dueck", "WHI"],
	[{"limb": Vector2(-0.5, 0.3), "look": Vector3(3, 1, -1)}, 1, "Grant Dueck", "GOP"], [{"limb": Vector2(0.5, 0.3), "look": Vector3(3, 1, 1)}, 1, "Grant Dueck", "ELV"], [{"look": Vector3(5, 0, 0), "keep": {"st": 0, "way": 0.0, "throw": 0.2}}, 1, "Grant Dueck", "RCR"]]
## Left- and right-handers, small to big.
var folk := [
	[{"person": {"shoots": "R", "height": 160, "weight": 52}}, 11, "Amy Fehr", "BUF"], [{"person": {"shoots": "L", "height": 160, "weight": 74}}, 12, "Amy Fehr", "RCR"], [{"person": {"shoots": "R", "height": 178, "weight": 82}}, 13, "Neil Cole", "THR"], [{"person": {"shoots": "L", "height": 178, "weight": 82}}, 14, "Neil Cole", "THR"],
	[{"person": {"shoots": "L", "height": 198, "weight": 80}}, 15, "Kurt Cole", "NOR"], [{"person": {"shoots": "R", "height": 198, "weight": 128}}, 16, "Kurt Cole", "GOP"], [{"person": {"shoots": "R"}, "has": true, "ball": Vector3(0.95, 0.07, 0.35), "vel": Vector2(4, 0)}, 7, "Wade Toews", "WHI"], [{"person": {"shoots": "L"}, "has": true, "side": -1.0, "ball": Vector3(0.95, 0.07, -0.35), "vel": Vector2(4, 0)}, 7, "Wade Toews", "WHI"],
	[{"person": {"shoots": "L"}, "windup": 0.4, "side": -1.0}, 21, "Darcy Cole", "THR"], [{"person": {"shoots": "L"}, "swing": "full", "age": 0.3, "delay": 0.1, "side": -1.0}, 44, "Carla Penner", "PEL"]]


func _initialize() -> void:
	if "hard" in OS.get_cmdline_user_args(): cases = hard
	if "keep" in OS.get_cmdline_user_args(): cases = keep
	if "folk" in OS.get_cmdline_user_args(): cases = folk
	var teams: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/teams.json")).teams
	if true:
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.6, 0.66, 0.74)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.55; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; root.add_child(e)
		var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-60, 40, 0); s.shadow_enabled = true; s.light_energy = 1.3; root.add_child(s)
		var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(60, 0.02, 60)), Shapes.mat(Color(0.85, 0.89, 0.93), 0.3), Vector3(0, -0.01, 0))
	for k in cases.size():
		var f := Figure.new(); var c: Array = cases[k]
		f.team_short = c[3]
		for t: Dictionary in teams:
			if t.short == c[3]: f.shirt = Color(t.shirt as String); f.trim = Color(t.trim as String)
		f.number = c[1]; f.called = c[2]; f.is_goalie = k == 8 and cases != folk and cases != hard or cases == keep; f.person = (c[0] as Dictionary).get("person", {}).duplicate(); if not f.person.is_empty(): f.person.merge({"name": c[2], "number": c[1]})
		f.role = "ref" if k == 10 else "player"
		root.add_child(f); figs.append(f)
	cam = Camera3D.new(); cam.fov = 32; root.add_child(cam); cam.make_current()
	process_frame.connect(_go)


func _go() -> void:
	n += 1
	for k in figs.size():
		var d := STILL.duplicate(); d.merge(cases[k][0], true)
		d.pos = Vector2((k / 6) * 3.2, (k % 6) * 1.9 - 4.7); d.face = PI * 0.0
		if n < 100: d.face = PI
		figs[k].pose(d, 1.0 / 60.0)
	if n < 100: cam.look_at_from_position(Vector3(-8.0, 2.0, 0), Vector3(0, 0.95, 0))
	else: cam.look_at_from_position(Vector3(-8.0, 2.8, 1.5), Vector3(0.3, 0.85, 0))
	if cases == keep or cases == folk:
		var nm := "look_keep" if cases == keep else "look_folk"
		cam.fov = 38; cam.look_at_from_position(Vector3(9.0, 3.4, 3.0), Vector3(1.4, 0.6, 0.2))
		if n == 170: shot(nm)
		if n == 175: quit()
		return
	if cases == hard:
		cam.fov = 40; cam.look_at_from_position(Vector3(8.6, 4.2, 5.5), Vector3(1.6, 0.6, 0.0))
		if n == 170: shot("look_hard")
		if n == 175: quit()
		return
	if n == 98: shot("look_front")
	if n == 180: shot("look_back"); 
	if n > 181 and n < 230: cam.fov = 24; cam.look_at_from_position(figs[2].position + Vector3(3.6, 1.5, 1.6), figs[2].position + Vector3(0.1, 0.95, 0.1))
	if n == 228: shot("look_close")
	if n > 232: quit()


func shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % nm)
