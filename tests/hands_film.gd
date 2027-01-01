extends SceneTree
## Where the hands are on the broom, from the front, as playtest showed it (R47): wrist shot, pass, big shot, stickhandling walking and running. R=1600x1000 tests/g.sh hands_film.gd [side] [back] [out=name] [no=8]  -> shots/hands_<name>.png
## Also measures: how far the hands are apart, as a share of the way from the top hand to the head. Without a window: only that, and the checks.
const W := 200
const H := 260
var bad := 0
func _initialize() -> void: _go.call_deferred()
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func at(f: Figure, b: String) -> Vector3: return f._now[f._id[b]].origin
func _go() -> void:
	await process_frame
	var show := DisplayServer.get_name() != "headless"; var no := int(arg("no", "8")); var sheet := Image.create(W * 8, H * 5, false, Image.FORMAT_RGB8)
	root.size = Vector2i(W * 2, H * 2)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.5; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-60, 60, 0); root.add_child(s); var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(90, 0.02, 25.0)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	var c := Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 34; var ball := Shapes.add(fl, Shapes.ball(0.08), Shapes.mat(Color(1, 0.35, 0.05), 0.4))
	# what, when it's pressed, and the eight moments of the picture
	var rows := [["wrist", [-6, 0, 2, 4, 6, 9, 14, 24]], ["pass", [-6, 0, 2, 4, 6, 9, 14, 24]], ["full", [-30, -8, 0, 3, 5, 8, 14, 26]], ["walk", [0, 5, 10, 15, 20, 25, 30, 35]], ["jog", [0, 7, 14, 21, 28, 35, 42, 49]]]
	for y in rows.size():
		var how: String = rows[y][0]; var g := Sim.new(Sim.load_balance(), 3); g.rpos = Vector2(-20, 0); var bk := -1.0 if "back" in OS.get_cmdline_user_args() else 1.0; g.bpos = Vector3(-19.2, 0.073, 0.3 * bk); var p: Runner = g.runners[0]; p.hand = 1.0; p.side = 0.6 * bk
		var a := Actor.new(Color("1f5fbf"), Color.WHITE, no); a.fig.person = {"name": "A B", "number": no, "shoots": "R", "height": 180, "weight": 84, "body": "m"}; a.fig.called = "A B"; a.fig.team_short = "THR"; root.add_child(a)
		var hit := []; var far := []; var steps := 0; var lefts := 0; var left_one := 0
		for n in range(-120, 60):
			var i := SimInput.new(); i.aim = Vector2(1, 0); i.side = bk
			match how:
				"wrist": i.wrist = n == 0
				"pass": i.pass_power = 0.5 if n == 0 else -1.0
				"full": i.windup = n > -45 and n < 0; i.release_shot = n == 0
				"walk": i.move = Vector2(0.4, 0)
				"jog": i.move = Vector2(1, 0)
			a.remember(p); g.step(i); a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT); ball.position = g.bpos
			var f := a.fig; var up := (at(f, "hand_l") - f._head_at).dot(-f._handle); var dn := (at(f, "hand_r") - f._head_at).dot(-f._handle); var share := absf(up - dn) / maxf(maxf(up, dn), 0.1)
			if how in ["wrist", "pass", "full"] and n >= 0 and n <= 8: hit.append(share);
			if n >= 0 and how in ["walk", "jog"]:
				steps += 1; far.append(share); var side := (g.ball2() - p.pos).dot(p.right()) * p.hand
				if side < 0.0: lefts += 1; left_one += int(f._way == Figure.Hold.REACH)
			if show and n in rows[y][1]:
				var here := Vector3(p.pos.x, 0, p.pos.y); var eye := Vector3(0.4, 1.3, 4.8) if "side" in OS.get_cmdline_user_args() else Vector3(4.6, 1.5, 0.2); c.look_at_from_position(here + eye, here + Vector3(eye.x if eye.x < 1.0 else 0.0, 0.82, 0.2 if eye.x > 1.0 else 0.0)); await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var hh := im.get_height(); im = im.get_region(Rect2i((im.get_width() - hh * W / H) / 2, 0, hh * W / H, hh)); im.resize(W, H, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((rows[y][1] as Array).find(n) * W, y * H))
		if hit: print("      %s: hands %.0f%% of the broom apart around the hit" % [how, hit.max() * 100.0])
		else: far.sort(); print("      %s: hands %.0f%% apart usually; ball on the other side %d of %d pictures, one hand in %d of them" % [how, far[far.size() / 2] * 100.0, lefts, steps, left_one])
		a.queue_free()
	if show: sheet.save_png("res://shots/hands_%s.png" % arg("out", "now"))
	quit(int(bad > 0))
