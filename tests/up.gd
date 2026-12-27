extends SceneTree
## Getting up, from every kind of fall. Without a window: does anything jump, sink or stretch on the way up?   -s tests/up.gd -- --no-settings
## With one (tests/g.sh up.gd [behind]): film strips in shots/up.png, one row for each kind, left to right in time.
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(6, 0.4, 0)}
const ROWS := [["front", 0.0, 0], ["front, knee up", 0.0, 2], ["right", PI * 0.5, 1], ["back", PI, 0], ["seat", PI, 1], ["left", -PI * 0.5, 3], ["dive", 0.0, 0], ["dive 2", 0.0, 3], ["knees", 0.0, 0]]
const AT := [0.0, 0.12, 0.24, 0.36, 0.48, 0.60, 0.72, 0.84, 0.96, 1.15]
var bad := 0
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var pics := DisplayServer.get_name() != "headless"; var c: Camera3D; var o: Image
	if pics:
		root.size = Vector2i(400, 340)
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.45; root.add_child(e)
		var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-60, 30, 0); s.shadow_enabled = true; root.add_child(s)
		var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(60, 0.02, 60)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
		c = Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 30
		o = Image.create_empty(200 * AT.size(), 170 * ROWS.size(), false, Image.FORMAT_RGB8)
	var b := Sim.load_balance()
	for row in ROWS.size():
		var what: String = ROWS[row][0]; var dive := "dive" in what; var knees := what == "knees"
		var f := Figure.new(); f.person = {"name": "A B", "number": 5 + row, "shoots": "R" if row % 4 != 1 else "L", "height": 178, "weight": 82, "body": "f" if row % 3 == 1 else "m"}
		f.called = "A B"; f.number = 5 + row; f.team_short = "THR"; f.shirt = Color("d9a400"); root.add_child(f)
		var up: float = b.knee_up_time if knees else b.up_dive if dive else b.up_time
		var pos := Vector2.ZERO; var way := Vector2.from_angle(ROWS[row][1]); var was := []; var worst := 0.0; var worst_at := ""; var deep := 0.0; var deep_at := ""; var last_v := []; var n_up := int(up * 60.0)
		for n in range(-70, 60 + 30):
			var d := STILL.duplicate(); d.kind = ROWS[row][2]; d.fall = ROWS[row][1]; d.dive = dive
			var u := clampf(n / 60.0 / up, 0.0, 1.0)
			if n < -60: d.vel = Vector2(3, 0)
			elif u < 1.0:
				d.st = 4 if knees else 3 if dive and n < -35 else 2
				d.rise = u > 0.0; d.up = u
				if u > 0.0 and not knees: pos += way * (0.9 if dive else float(b.up_move)) / up / 60.0
			d.pos = pos
			f.pose(d, 1.0 / 60.0)
			var now := ["head", "pelvis", "hand_l", "hand_r", "foot_l", "foot_r", "calf_l", "calf_r", "spine_03"].map(func(x: String) -> Vector3: return f.global_transform * f._now[f._id[x]].origin)
			if n > 0 and n < n_up + 12:
				for k in now.size():
					var v: float = (now[k] as Vector3).distance_to(was[k]) * 60.0
					if v > worst: worst = v; worst_at = "%s at %.2f" % [["head", "hips", "left hand", "right hand", "left foot", "right foot", "left knee", "right knee", "chest"][k], n / 60.0 / up]
				var low := f.lowest()
				for k: String in low:
					if -low[k] > deep: deep = -low[k]; deep_at = "%s at %.2f" % [k, n / 60.0 / up]
			was = now
			var i := -1
			for k in AT.size():
				if n == int(round(AT[k] * up * 60.0)): i = k
			if pics and i >= 0:
				var mid := way * (0.35 if not knees else 0.0)
				var side := -1.0 if "behind" in OS.get_cmdline_user_args() else 1.0
				c.look_at_from_position(Vector3(mid.x + 2.4, 1.5, mid.y + 4.6 * side), Vector3(mid.x, 0.75, mid.y))
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(200, 170, Image.INTERPOLATE_LANCZOS)
				o.blit_rect(im, Rect2i(0, 0, 200, 170), Vector2i(i * 200, row * 170))
		var ok := worst < 9.5 and deep < 0.03
		bad += int(not ok)
		print("ok    " if ok else "FAIL  ", "getting up, %s: fastest %.1f m/s (%s), %.1f cm into the ice %s" % [what, worst, worst_at, deep * 100, deep_at])
		f.queue_free()
	if pics: o.save_png("res://shots/up%s.png" % ("_behind" if "behind" in OS.get_cmdline_user_args() else ""))
	print("UP: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
