extends SceneTree
## Film strips of the dive, side on and close: one row for each kind, left to right in time. tests/g.sh dive.gd [front] [knees...]: shots/dive.png
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO}
const AT := [2, 5, 8, 12, 16, 21, 30, 45, 49, 52, 56, 61]
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	root.size = Vector2i(400, 260)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.45; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-80, 20, 0); s.shadow_enabled = true; root.add_child(s)
	var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(60, 0.02, 60)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	var c := Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 30
	var front := "front" in OS.get_cmdline_user_args(); var ball := "ball" in OS.get_cmdline_user_args()
	var o := Image.create_empty(300 * AT.size(), 195 * 6, false, Image.FORMAT_RGB8)
	for kind in 6:
		var f := Figure.new(); f.person = {"name": "A B", "number": 5 + kind, "shoots": "R", "height": 178, "weight": 82, "body": "f" if kind % 3 == 0 else "m"}
		f.called = "A B"; f.number = 5 + kind; f.team_short = "THR"; f.shirt = [Color("d9a400"), Color("7fc4ff"), Color("c3282d"), Color("1a9c8b"), Color("7a4a26"), Color("6b3fc4")][kind]; root.add_child(f)
		var x := 0.0
		for n in range(-40, 80):
			var d := STILL.duplicate(); d.kind = kind; d.fall = 0.0
			var v := 5.8 if n < 0 else (maxf(6.8 - n * 0.05, 0.0) if n < 27 else maxf(5.4 - (n - 27) * 0.1, 0.0))
			if n >= 65: v = 0.0
			x += v / 60.0; d.vel = Vector2(v, 0); d.pos = Vector2(x, 0)
			d.dive = n >= 0 and n < 65; d.st = 0 if n < 0 or n >= 65 else (3 if n < 27 else 2)
			if n >= 0: d.dive_t = n / 60.0
			d.rise = n >= 47 and n < 65
			if ball and n > 14 and n < 60: d.ball = Vector3(1.95, 0.073, 0.1); d.has = true
			f.pose(d, 1.0 / 60.0)
			var i := AT.find(n)
			if i >= 0:
				if front: c.look_at_from_position(Vector3(x + 5.5, 2.4, 1.8), Vector3(x + 0.6, 0.35, 0))
				else: c.look_at_from_position(Vector3(x + 0.5, 1.0, 5.4), Vector3(x + 0.5, 0.62, 0))
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(300, 195, Image.INTERPOLATE_LANCZOS)
				o.blit_rect(im, Rect2i(0, 0, 300, 195), Vector2i(i * 300, kind * 195))
		f.queue_free()
	o.save_png("res://shots/dive.png"); quit()
