extends SceneTree
## The ball between your own feet when you turn right round with it, walking or just out of a jog (playtest, R47). Only in practice so far.
## tests/h.sh legs_through.gd      R=1600x700 tests/g.sh legs_through.gd  -> shots/legs_through.png (from the front, from the side, a left-handed one, and one to the backhand)
const W := 200
const H := 200
var bad := 0; var c: Camera3D; var sheet: Image; var ball: Node3D; var show := DisplayServer.get_name() != "headless"
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _initialize() -> void: _go.call_deferred()
## how = [speed on the stick, seconds of nothing before the turn, sprint, degrees round]. Gives what happened.
func turn(how: Array, hand: float, back := false, row := -1, side := false, press := "", when := 0) -> Dictionary:
	var g := Sim.new(Sim.load_balance(), 3); g.rpos = Vector2(-10, 0); var p: Runner = g.runners[0]; p.hand = hand; p.side = 0.6 * hand * (-1.0 if back else 1.0); g.bpos = Vector3(-9.2, 0.073, 0.3 * signf(p.side))
	var a := Actor.new(Color("1f5fbf"), Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "R" if hand > 0 else "L", "height": 184, "weight": 84, "body": "m"}; a.fig.called = "A B"; a.fig.team_short = "THR"; root.add_child(a)
	var rest := int(how[1] * 60.0); var o := {"did": false, "near": 9.0, "lost": 0, "into": 0.0, "far": 0.0, "fast": 0.0, "shot": -1, "at": -1, "took": 0, "gone": 0.0, "end": 0.0}; var was := Vector2.ZERO; var pic := 0; var t0 := 90 + rest; var hd := Vector3.ZERO
	for n in 260:
		var i := SimInput.new(); i.aim = Vector2.from_angle(deg_to_rad(how[3])) if n >= t0 else Vector2(1, 0)
		if n < 90: i.move = Vector2(how[0], 0); i.sprint = how[2]
		elif n >= t0: i.move = Vector2.from_angle(deg_to_rad(how[3])) * how[0]
		if press != "" and n == t0 + when:
			match press:
				"wrist": i.wrist = true
				"pass": i.pass_power = 0.5
		was = g.ball2() - p.pos; a.remember(p); g.step(i); a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT)
		if press != "" and n > t0 + when and o.shot < 0 and g.ballv2().length() > 11.0: o.shot = n - t0 - when
		if p.legs_t > 0.0 and o.at < 0: o.did = true; o.at = n
		var h: Vector3 = a.fig._now[a.fig._id["head"]].origin
		if n > 0 and hd != Vector3.ZERO: o.fast = maxf(o.fast, h.distance_to(hd))
		hd = h
		if o.at >= 0:
			var now := g.ball2() - p.pos
			if p.legs_t > 0.0: o.took += 1; o.near = minf(o.near, Geometry2D.get_closest_point_to_segment(Vector2.ZERO, was, now).length()); if a.fig.touch_gap < 8.0: o.into = minf(o.into, a.fig.touch_gap)
			if press == "": o.lost += int(not p.has_ball)
			o.gone = maxf(o.gone, now.length()); if n == o.at + 40: o.end = rad_to_deg(absf(angle_difference(p.face, i.move.angle()))); o.front = now.dot(p.fwd())
		if row >= 0 and show and n >= t0 and (n - t0) % 5 == 0 and pic < 8:
			ball.position = g.bpos; var at := Vector3(p.pos.x, 0, p.pos.y); var eye := Vector3(0.3, 1.4, 4.4) if side else Vector3(4.4, 1.5, 0.3)
			c.look_at_from_position(at + eye, at + Vector3(0, 0.75, 0)); await process_frame; await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var hh := im.get_height(); im = im.get_region(Rect2i((im.get_width() - hh) / 2, 0, hh, hh)); im.resize(W, H, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(pic * W, row * H)); pic += 1
	a.queue_free(); return o
func _go() -> void:
	await process_frame
	if show:
		sheet = Image.create(W * 8, H * 4, false, Image.FORMAT_RGB8); var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.5; root.add_child(e)
		var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-60, 60, 0); root.add_child(s); var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(90, 0.02, 25.0)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
		c = Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 30; ball = Shapes.add(fl, Shapes.ball(0.08), Shapes.mat(Color(1, 0.35, 0.05), 0.4))
	var row := 0
	for one: Array in [["walking, right-handed", [0.4, 0.0, false, 180.0], 1.0, false, false], ["  from the side", [0.4, 0.0, false, 180.0], 1.0, false, true], ["out of a jog, left-handed", [1.0, 0.3, false, 170.0], -1.0, false, false], ["with the ball on the backhand", [0.4, 0.0, false, 195.0], 1.0, true, false]]:
		var o := await turn(one[1], one[2], one[3], row, one[4]); row += 1
		check("%s: between the feet, and they have it in front again" % one[0], o.did and o.near < 0.16 and o.lost == 0 and o.end < 12.0 and o.get("front", 0.0) > 0.4 and o.gone < 1.5, "%.0f cm from the middle, %.2f s, %.0f degrees off, %.2f m in front, at most %.2f m away" % [o.near * 100, o.took / 60.0, o.end, o.get("front", 0.0), o.gone])
		check("  the broom goes round the ball", o.into > -0.035, "%.1f cm into it" % (-o.into * 100)); check("  no jumping", o.fast < 0.12, "%.1f cm in a picture" % (o.fast * 100))
	for no: Array in [["sprinting", [1.0, 0.0, true, 180.0]], ["at a full jog", [1.0, 0.0, false, 180.0]], ["standing there for a while", [0.4, 1.6, false, 180.0]], ["only a quarter turn", [0.4, 0.0, false, 90.0]]]:
		check("%s: not then" % no[0], not (await turn(no[1], 1.0)).did)
	for press: String in ["wrist", "pass"]:
		var late := 0; var never := 0
		for when in range(0, 40, 3):
			var o := await turn([0.4, 0.0, false, 180.0], 1.0, false, -1, false, press, when); never += int(o.shot < 0); late = maxi(late, o.shot)
		check("%s goes whenever it's pressed" % press, never == 0 and late <= 36, "%d never, at most %.2f s later" % [never, late / 60.0])
	var teams := Teams.load_all(); var m := Match.create(Sim.load_balance(), Match.load_rules(), teams[0], teams[1], 3); check("in games too", m.n("legs_games") > 0.0)
	if show: sheet.save_png("res://shots/legs_through.png")
	print("LEGS THROUGH: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
