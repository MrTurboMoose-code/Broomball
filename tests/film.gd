extends SceneTree
## Film strips of one move, played by the game itself and seen from the front, the side and above. tests/g.sh film.gd what=knees|wrist|half|full|golf|pass|slam [left] [run] [back] [cross]  -> shots/film_<what>.png
## what=slam: somebody is hit into the boards. from=back|front|side
const W := 300
const H := 230
func _initialize() -> void: _go.call_deferred()


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d


func _go() -> void:
	await process_frame
	var what := arg("what", "knees"); var args := OS.get_cmdline_user_args(); var left := "left" in args; var bk := -1.0 if "back" in args else 1.0      # back: the ball on the backhand
	root.size = Vector2i(W * 4 / 3, H * 4 / 3)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.5; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-70, 20, 0); s.shadow_enabled = true; root.add_child(s)
	var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(90, 0.02, 25.0)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	var wall := Shapes.add(fl, Shapes.box(Vector3(60, 1.1, 0.1)), Shapes.mat(Color(0.9, 0.75, 0.3), 0.6), Vector3(0, 0.55, -12.55))      # the inside of the boards is at 12.5
	wall.visible = what == "slam"
	var c := Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 32
	var at: Array = {"knees": [0, 4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 50], "slam": [0, 3, 6, 9, 12, 16, 20, 25, 30, 36, 45, 60, 90]}.get(what, [-20, -8, -2, 0, 2, 4, 5, 7, 10, 14, 20, 27, 36])
	var o := Image.create_empty(W * at.size(), H * 3, false, Image.FORMAT_RGB8)
	for view in 3:
		var g := Sim.new(Sim.load_balance(), 3); g.rpos = Vector2(4, 0); g.bpos = Vector3(4.8, 0.073, 0.3 * bk * (-1.0 if left else 1.0)); g.golf_style = what == "golf"
		var p: Runner = g.runners[0]; p.hand = -1.0 if left else 1.0; p.side = 0.6 * p.hand * bk
		var a := Actor.new(Color("1f5fbf"), Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "L" if left else "R", "height": 180, "weight": 84, "body": "m"}; a.fig.called = "A B"; a.fig.team_short = "THR"; root.add_child(a)
		var ball := Shapes.add(fl, Shapes.ball(0.08), Shapes.mat(Color(1, 0.35, 0.05), 0.4))
		var hitter: Runner = null; var b: Actor = null
		if what == "slam":
			g.bpos = Vector3(20, 0.073, 0); p.pos = Vector2(4, -11.7); p.face = {"back": PI * 0.5, "front": -PI * 0.5, "side": 0.0}[arg("from", "side")]; p.vel = Vector2(1.5, 0)
			hitter = Runner.new(); hitter.idx = 1; hitter.team = 1; hitter.att = -1.0; hitter.pos = Vector2(4.0, -10.3); hitter.face = -PI * 0.5; g.runners.append(hitter)
			b = Actor.new(Color("c3282d"), Color.WHITE, 5); b.fig.team_short = "RCR"; root.add_child(b)
		var hold := {"wrist": 0, "pass": 0, "half": 14, "full": 34, "golf": 56}
		for n in range(-70, 95):
			var i := SimInput.new(); i.aim = Vector2(1, 0); i.side = p.hand * bk
			if "run" in args or what == "knees" and n < 0: i.move = Vector2(0.9, 0)
			if "cross" in args:                              # cutting across to the backhand, then shooting at the net without touching the side button
				i.side = p.hand; i.move = Vector2(0, -p.hand); i.aim = i.move; i.has_point = true; i.point = Vector3(27, 0.4, 0)
				if n == -70: p.pos = Vector2(14, 5.0 * p.hand); p.face = i.move.angle(); g.bpos = Vector3(14, 0.073, 4.2 * p.hand)
			if what == "slam":
				i = SimInput.new()
				if n < 0: p.pos = Vector2(4, -11.7) ; p.vel = Vector2.ZERO; hitter.pos = Vector2(4.0, -10.6); hitter.vel = Vector2.ZERO; hitter.face = -PI * 0.5
				if n == 0: hitter.vel = Vector2(0, -float(arg("fast", "6.5"))); hitter.hit_dir = Vector2(0, -1); hitter.hit_t = 0.3
			match what:
				"knees": i.knee = n >= 0 and n < 36
				"wrist": i.wrist = n == 0
				"pass": i.pass_power = 0.5 if n == 0 else -1.0
				"flip": i.flip_power = 0.7 if n == 0 else -1.0
				"half", "full", "golf": i.windup = n < 0 and n >= -int(hold[what]); i.release_shot = n == 0
			a.remember(p)
			if b: b.remember(hitter)
			g.step(i)
			a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT)
			if b: b.tick(g, hitter, Sim.DT); b.show_runner(g, hitter, g.bpos, 1.0, Sim.DT)
			ball.position = g.bpos
			var k := at.find(n)
			if n in at and view == 0: print(n, " st ", p.st, " ball ahead %.2f across %.2f  gap %.2f  edge %.2f" % [(g.ball2() - p.pos).dot(p.fwd()), (g.ball2() - p.pos).dot(p.right()), a.fig.touch_gap, Rink.edge(p.pos)])
			if k >= 0:
				var mid := Vector3(p.pos.x, 0.7, p.pos.y)
				if what == "slam": mid = Vector3(p.pos.x, 0.8, -12.0)
				c.look_at_from_position(mid + [Vector3(0.35, 0.7, 5.4) if not left else Vector3(0.35, 0.7, -5.4), Vector3(5.6, 0.7, 0.01) if what != "slam" else Vector3(5.6, 0.5, 0.6), Vector3(0.45, 6.2, 0.01)][view], mid + Vector3(0.35 if view != 1 else 0.0, 0, 0))
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(W, H, Image.INTERPOLATE_LANCZOS)
				o.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k * W, view * H))
		a.queue_free(); ball.queue_free()
		if b: b.queue_free()
	o.save_png("res://shots/film_%s%s.png" % [what, ("_left" if left else "") + ("_cross" if "cross" in args else "")]); quit()
