extends SceneTree
## Carrying the ball as the game does it, seen from the front, as single pictures to make a video of. tests/g.sh carry_film.gd how=stand|walk|jog|weave [secs=4] [every=2]  -> shots/carry/<how>_000.png
## Also says how often the ball is touched and how far it goes from side to side.
const W := 480
const H := 640
func _initialize() -> void: _go.call_deferred()
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d
func _go() -> void:
	await process_frame
	var how := arg("how", "stand"); var secs := float(arg("secs", "4")); var every := int(arg("every", "2"))
	root.size = Vector2i(W, H)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.5; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-70, 60, 0); s.shadow_enabled = true; root.add_child(s)
	var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(90, 0.02, 25.0)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	for k in range(-22, 23): Shapes.add(fl, Shapes.box(Vector3(0.04, 0.022, 25.0)), Shapes.mat(Color(0.6, 0.66, 0.75), 0.4), Vector3(k * 2.0, -0.01, 0))      # so you can see them move
	var c := Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 38
	var g := Sim.new(Sim.load_balance(), 3); g.rpos = Vector2(-20, 0); g.bpos = Vector3(-19.2, 0.073, 0.3)
	var p: Runner = g.runners[0]; p.hand = 1.0; p.side = 0.6
	var a := Actor.new(Color("1f5fbf"), Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "R", "height": 180, "weight": 84, "body": "m"}; a.fig.called = "A B"; a.fig.team_short = "THR"; root.add_child(a)
	var ball := Shapes.add(fl, Shapes.ball(0.08), Shapes.mat(Color(1, 0.35, 0.05), 0.4))
	DirAccess.make_dir_recursive_absolute("res://shots/carry")
	var taps := 0; var was := g.touches; var lo := 9.0; var hi := -9.0; var gap := 0.0; var shot := 0; var steps := int(secs * 60)
	for n in range(-90, steps):
		var i := SimInput.new(); i.aim = Vector2(1, 0)
		if how == "walk": i.move = Vector2(0.4, 0)
		if how == "jog": i.move = Vector2(1, 0)
		if how == "weave": i.move = Vector2(1, 0.7 * sin(n * 0.07))
		a.remember(p); g.step(i); a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT); ball.position = g.bpos
		if n < 0: was = g.touches; continue
		if g.touches != was: taps += 1; was = g.touches
		var z := (g.ball2() - p.pos).dot(p.right()); lo = minf(lo, z); hi = maxf(hi, z); gap += maxf(a.fig.touch_gap, 0.0)
		if n % every == 0:
			var at := Vector3(p.pos.x, 0, p.pos.y)
			c.look_at_from_position(at + Vector3(4.2, 1.35, 0.15), at + Vector3(0, 0.82, 0.15))
			await process_frame; await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("res://shots/carry/%s_%03d.png" % [how, shot]); shot += 1
	print("%s: %.1f m/s, touched %.1f times a second, from %.2f to %.2f m to the side, broom %.0f mm from the ball on average" % [how, p.vel.length(), taps / secs, lo, hi, gap / steps * 1000.0]); quit()
