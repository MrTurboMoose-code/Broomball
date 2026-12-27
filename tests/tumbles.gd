extends SceneTree
## Every way of going down and every stumble in data/falls.json: nothing under the ice, no jumps, and they look different. With a window: tests/g.sh tumbles.gd [stumbles|ko]: film strips in shots/tumbles*.png
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO}
const AT := [2, 6, 10, 14, 18, 22, 27, 33, 42, 60, 88, 100, 112]
var bad := 0
func _initialize() -> void: _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("ok    " if ok else "FAIL  ", what, "  ", more); bad += int(not ok)
func _go() -> void:
	await process_frame
	var pics := DisplayServer.get_name() != "headless"; var args := OS.get_cmdline_user_args(); var stumbles := "stumbles" in args
	var c := Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 30
	if pics:
		root.size = Vector2i(400, 300)
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.45; root.add_child(e)
		var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-80, 20, 0); s.shadow_enabled = true; root.add_child(s)
		var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(60, 0.02, 60)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	var names: Array = (Figure.falls.ways as Dictionary).keys()
	if stumbles: names = ["wobble", "knee", "round", "windmill"]
	elif pics: names = names.filter(func(x: String) -> bool: return x.begins_with("ko_") == ("ko" in args))
	var o := Image.create_empty(150 * AT.size(), 160 * names.size(), false, Image.FORMAT_RGB8)
	var deep := 0.0; var deep_at := ""; var jump := 0.0; var jump_at := ""; var paths := {}
	for row in names.size():
		var nm: String = names[row]
		for way: float in ([PI] if nm in ["feet_out", "fly", "whirl"] or nm.begins_with("ko_") else [0.0]) if pics else [0.0, PI * 0.5, PI, 2.4]:
			for lefty in (1 if pics else 2):
				var f := Figure.new(); f.person = {"name": "A B", "number": 5 + row, "shoots": "L" if lefty else "R", "height": 178, "weight": 82, "body": "f" if row % 3 == 0 else "m"}
				f.called = "A B"; f.number = 5 + row; f.team_short = "THR"; f.shirt = [Color("d9a400"), Color("7fc4ff"), Color("c3282d"), Color("1a9c8b"), Color("7a4a26"), Color("6b3fc4")][row % 6]; root.add_child(f)
				var x := 0.0; var was: Array = []; var track: Array = []; var fast := 0.0
				for n in range(-30, 135):
					var d := STILL.duplicate(); var v := 3.0 if n < 0 else maxf(3.0 - n * 0.1, 0.0)
					if nm.begins_with("ko_"): v = 0.0; d.hands = [Vector3(0.1, 0.9, -0.27), Vector3(0.1, 0.9, 0.27)]
					x += v * cos(way) / 60.0; d.vel = Vector2(v * cos(way), 0); d.pos = Vector2(x, 0); d.fall = way; d.kind = row % 6 if way != PI or row % 3 != 1 else (row + 1) % 6; d.spin = 1.0
					if stumbles:
						if n >= 0 and n < 27: d.merge({"st": 1, "trips": nm, "trip_k": n / 27.0}, true)
					elif n >= 0 and n < 125:
						d.merge({"st": 2, "tumble": nm, "rise": n >= 68, "up": clampf((n - 68) / 57.0, 0.0, 1.0)}, true)
					f.pose(d, 1.0 / 60.0)
					if n < 0: continue
					var low := f.lowest()
					for k: String in low:
						if -low[k] > deep: deep = -low[k]; deep_at = "%s %.1f %s frame %d" % [nm, way, k, n]
					var here: Array = ["head", "pelvis", "foot_l", "foot_r", "hand_l", "hand_r"].map(func(b: String) -> Vector3: return f.global_transform * (f._now[f._id[b]] as Transform3D).origin)
					if not was.is_empty():
						for k in 6:
							var step: float = (here[k] as Vector3).distance_to(was[k])
							if step > jump: jump = step; jump_at = "%s %.1f lefty %d part %d frame %d" % [nm, way, lefty, k, n]
					was = here
					if way == 0.0 and not lefty and n < 45: track.append_array(here)
					var i := AT.find(n)
					if pics and i >= 0:
						c.look_at_from_position(Vector3(x * 0.5 + 0.4 * cos(way), 1.3, 6.4), Vector3(x * 0.5 + 0.4 * cos(way), 0.75, 0))
						await process_frame; await RenderingServer.frame_post_draw
						var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(214, 160, Image.INTERPOLATE_LANCZOS)
						o.blit_rect(im, Rect2i(32, 0, 150, 160), Vector2i(i * 150, row * 160))
				paths[nm] = track if not track.is_empty() else paths.get(nm, []); f.queue_free()
	if pics: o.save_png("res://shots/tumbles%s.png" % ("_stumbles" if stumbles else "_ko" if "ko" in args else ""))
	check("nothing goes under the ice", deep < 0.04, "deepest %.1f cm, %s" % [deep * 100, deep_at])
	check("nothing jumps", jump < 0.40, "%.0f cm in one picture, %s" % [jump * 100, jump_at])
	if not pics:
		var same := 9.0; var pair := ""
		for a in names.size():
			for b in range(a + 1, names.size()):
				var gap := 0.0
				for j in mini(paths[names[a]].size(), paths[names[b]].size()): gap = maxf(gap, (paths[names[a]][j] as Vector3).distance_to(paths[names[b]][j]))
				if gap < same: same = gap; pair = "%s and %s" % [names[a], names[b]]
		check("no two alike on the way down", same > 0.25, "closest: %s, %.0f cm" % [pair, same * 100])
		for by: String in Figure.falls.by: for nm: String in Figure.falls.by[by]: if not Figure.falls.ways.has(nm): check("%s is a way of falling" % nm, false)
	print("TUMBLES: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
