extends SceneTree
## The goalie follows a ball round beside and behind the net, and jumps for high ones (playtest, R42).
## godot --headless --path . -s tests/goalie_turns.gd     X="--fixed-fps 60" tests/g.sh goalie_turns.gd saves shots/goalie_turns.png, 8 steps a row
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _go() -> void:
	var pics := DisplayServer.get_name() != "headless"
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false; main.benches.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	main.officials.visible = false
	var sheet := Image.create(8 * 300, 5 * 300, false, Image.FORMAT_RGB8); var row := 0
	for what: Array in [["round", 0.0], ["loose", 0.0], ["high", 0.1], ["high", -0.5], ["lob", 0.2]]:
		var w := Match.create(Sim.load_balance().duplicate(true), Match.load_rules(), main.teams[row], main.teams[row + 1], 12 + row); w.human_team = []; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.open_air = false
		var g := w.goalies[1]; var s := g.side; var t: Dictionary = main.teams[row]; w.m._zone = s; var c: Runner = null
		for p: Runner in w.runners:
			if not p.out: p.pos = Vector2(-10.0 - p.idx, 9.0) * s
			if c == null and p.team != g.team: c = p
		var a := Actor.new(Color(t.shirt as String), Color(t.trim as String), 30, true); main.add_child(a); a.fig.wear(t, w.m.teams[g.team].goalie if w.m.teams[g.team].has("goalie") else {}, [Color(t.shirt as String), Color(t.trim as String), Color(t.trim as String)])
		var got: Array[Image] = []; var most := 0.0; var up := 0.0; var off := 0.0; var near := 99.0; var wild := 0.0; var was := 0.0
		for k in 330:
			var rolls: bool = what[0] in ["round", "loose"]
			if rolls:                                     # from out in front, round the corner, along behind the net and out the other side
				var q := clampf((k - 40) / 240.0, 0.0, 1.0); var ang := lerpf(0.0, PI * 1.7, q); var far := 3.0
				w.bpos = Vector3((27.0 - cos(ang) * far) * s if absf(sin(ang)) > 0.0 else 24.0 * s, 0.073, sin(ang) * far); w.bvel = Vector3.ZERO
				w.bpos.x = clampf(w.bpos.x * s, 20.0, 29.0) * s
				if what[0] == "round": c.pos = w.ball2() + Vector2(0.5 * s, 0.3); c.st = Sim.St.RUN; w.carrier = c.idx; c.has_ball = true
				else: w.carrier = -1; w.dead_t = 0.0
			elif k == 40:
				w.carrier = -1; w.shot_live = what[0] == "high"; w.shot_by = c.idx; w.shot_react = 0.1; w.shot_read = Vector2(0.02, 0.0); w.shot_far = 0.0
				w.bpos = Vector3(s * 16.0, 0.2, what[1]); w.bvel = w.velocity_to(w.bpos, Vector3(26.0 * s, 1.5, what[1]), 19.0) if what[0] == "high" else Vector3(11.5 * s, 6.6, 0.0)
			elif k < 40: w.bpos = Vector3(s * 16.0, 0.2, what[1]); w.bvel = Vector3.ZERO; w.shot_live = false
			a.remember_goalie(g)
			if rolls: w.tick += 1; w.seen.push_front(w.bpos); w.seen.resize(mini(w.seen.size(), 30)); w.seen_v.push_front(w.bvel); w.seen_v.resize(mini(w.seen_v.size(), 30)); w.touches = 5; g.step(w)
			else:
				var i: Array[SimInput] = []
				for p: Runner in w.runners: i.append(SimInput.new())
				w.step([], i)
			a.saves(w.events, g, w.bpos); a.show_goalie(g, w.bpos, 1.0, 1.0 / 60.0); main.ball.global_position = w.bpos; main.ball.visible = true
			if 'say' in OS.get_cmdline_user_args() and what[0] == 'lob' and k > 40 and k < 100: print(k, ' ball ', w.bpos.snappedf(0.01), ' v ', w.bvel.snappedf(0.1), ' g ', g.pos, ' st ', g.st, ' dead ', w.dead_t, ' carrier ', w.carrier)
			most = maxf(most, absf(g.turn)); up = maxf(up, g.air); wild = maxf(wild, absf(g.turn - was)); was = g.turn
			if rolls and k > 60 and g.st == Goalie.UP: off = maxf(off, absf(g.turn - wrapf((w.ball2() - g.pos).angle() - (PI if s > 0.0 else 0.0), -PI, PI)))
			if pics and got.size() < 8 and (rolls and k >= 40 and (k - 40) % 34 == 0 or not rolls and k >= 58 and (k - 58) % 4 == 0):
				var at := Vector3(27.0 * s, 0.8, 0) if rolls else Vector3(g.pos.x, 1.0, g.pos.y); main.cam.fov = 40; main.cam.look_at_from_position(at + Vector3(-4.6 * s, 3.4, 2.2) if rolls else at + Vector3(-3.4 * s, 0.6, 2.6), at + Vector3(-0.3 * s, -0.2, 0))
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var z := im.get_height(); im = im.get_region(Rect2i((im.get_width() - z) / 2, 0, z, z)); im.resize(300, 300, Image.INTERPOLATE_LANCZOS); got.append(im)
		for k in got.size(): sheet.blit_rect(got[k], Rect2i(0, 0, 300, 300), Vector2i(k * 300, row * 300))
		match what[0]:
			"round": check("somebody carries it round the net: they turn with it", most > 0.6 and wild < 0.2, "up to %.0f degrees, %.0f at most in a step" % [rad_to_deg(most), rad_to_deg(wild)])
			"loose": check("loose, all the way round: past sideways, and never a jerk", most > 1.6 and wild < 0.25, "up to %.0f degrees, %.0f at most in a step" % [rad_to_deg(most), rad_to_deg(wild)])
			_: check("%s: they jump for it" % what[0], up > 0.10, "%.0f cm off the ice, state %d" % [up * 100, g.st])
		a.visible = false; row += 1
	if pics: sheet.save_png("res://shots/goalie_turns.png")
	print("GOALIE TURNS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
