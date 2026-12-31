extends SceneTree
## Hit hard where there's no glass: over the boards, a moment later they climb back. Hurt: they stay there until the whistle (playtest, R46).
## tests/h.sh over_boards.gd      Pictures: R=1280x720 tests/g.sh over_boards.gd pics [place=lake] [side=1]  -> shots/over_<place>_<side>.png
var bad := 0
func check(what: String, ok: bool, more := "") -> void: print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d
func _initialize() -> void:
	if "pics" in OS.get_cmdline_user_args(): _pics.call_deferred()
	else: _sim()
func _place(w: Sim, at: Vector2, fast: float, who := 1) -> Array:
	var me: Runner = w.runners[0]; var q: Runner = null
	for p: Runner in w.runners:
		if p.team != me.team and not p.out and q == null: q = p
		if p != me and p != q: p.pos = Vector2(-6.0 - p.idx, 4.0 - p.idx * 0.9)
	var dir := Vector2(0, signf(at.y)); q.pos = at; q.vel = Vector2.ZERO; q.face = 0.4 * who; me.pos = at - dir * 0.95; me.face = dir.angle(); me.vel = dir * fast; me.hit_dir = dir; me.hit_t = 0.3; me.hit_cool = 0.0
	return [me, q]
func _match(place: String, n: int) -> Sim:
	var all := Teams.load_all(); var r := Match.load_rules(); r.place = place; r.injuries = false; r.fights = false; r.penalties = false; r.contact = "big"
	var w := Match.create(Sim.load_balance(), r, all[n % 8], all[(n + 3) % 8], n + 5); w.human_team.assign([0]); w.ctrl0 = 1; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 9.0; w.dead_t = 0.0; w.bpos = Vector3(-8, 0.073, -4)
	return w
func _sim() -> void:
	var got := {}
	for c: Array in [["arena", Vector2(4, 11.6), 7.5, true], ["arena", Vector2(4, -11.6), 7.5, false], ["lake", Vector2(4, -11.6), 7.5, true], ["lake", Vector2(-17, 11.6), 7.5, true], ["arena", Vector2(17, 11.6), 7.5, false], ["arena", Vector2(4, 11.6), 3.6, false]]:
		var over := 0; var back := 0; var lost := 0.0
		for n in 12:
			var w := _match(c[0], n); var two := _place(w, c[1] - Vector2(0, signf(c[1].y) * 0.05 * (n % 6)), c[2]); var q: Runner = two[1]; var went := false; var t := 0
			var far := 0.0
			for k in 330:
				var ai: Array[SimInput] = []; for p: Runner in w.runners: ai.append(SimInput.new())
				w.step([SimInput.new()], ai)
				if q.over != 0.0: went = true; t += 1; far = maxf(far, absf(q.pos.y))
				elif went: break
			over += int(went); back += int(went and q.st == Sim.St.RUN and Rink.edge(q.pos) < 0.0 and far > 13.0 and t < 300 and t > 120); lost = maxf(lost, t / 60.0)
		check("%s at %s, %.1f m/s: %s" % [c[0], c[1], c[2], "over they go" if c[3] else "they stay in"], over >= 10 if c[3] else over == 0, "%d of 12, %d came back, %.1f s" % [over, back, lost]); if c[3]: check("and they come back", back == over)
	var w := _match("lake", 2); var q: Runner = _place(w, Vector2(4, 11.6), 7.5)[1]; w.set_ctrl(0, 1); var stayed := true; var where := 0.0
	for k in 420:
		var ai: Array[SimInput] = []; for p: Runner in w.runners: ai.append(SimInput.new())
		if q.over != 0.0 and w.m.hurt_who < 0 and k < 20: w.m.hurt_who = q.idx; w.m.hurt_t = 5.0
		w.bpos = Vector3(-8, 0.073, -4); w.bvel = Vector3.ZERO; w.free_ball(null); w.step([SimInput.new()], ai)
		if k > 30 and w.m.phase == Match.Ph.PLAY: stayed = stayed and q.over != 0.0 and q.lying(); where = maxf(where, k / 60.0)
	check("hurt: they stay there until the whistle", stayed and where > 4.0 and w.m.phase != Match.Ph.PLAY, "%.1f s, %s" % [where, w.m.why])
	print("OVER BOARDS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
func _pics() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main)
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.opt.auto = false; seed(int(arg("seed", "5")))
	for k in 5: await process_frame
	var place := arg("place", "lake"); var side := float(arg("side", "1")); main.opt.place = place; main.opt.ice = "cold"; main.set_quality("high"); main.start_game(); main.menu.close()
	for k in 40: await physics_frame
	main.hud.visible = false; main.set_physics_process(false); main.set_process(false); var w: Sim = main.sim; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.dead_t = 0.0; w.contact = "big"; w.m.r.injuries = false
	w.bpos = Vector3(2, 0.073, side * 9.0); var two := _place(w, Vector2(6, side * 11.5), 7.5); var q: Runner = two[1]
	for a in main.actors.size(): main.actors[a].was_pos = w.runners[a].pos
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 42.0; cam.position = Vector3(5.0, 2.6, side * 6.0); cam.look_at_from_position(cam.position, Vector3(6.2, 0.9, side * 12.6)); cam.current = true
	var s := Vector2i(480, 270); var sheet := Image.create(s.x * 4, s.y * 5, false, Image.FORMAT_RGB8); var n := 0; var at := 0
	while n < 20 and at < 260:
		var ai: Array[SimInput] = []; for p: Runner in w.runners: ai.append(SimInput.new())
		w.dead_t = 0.0; w.bpos = Vector3(2, 0.073, side * 9.0); w.bvel = Vector3.ZERO
		for a in main.actors.size(): main.actors[a].remember(w.runners[a])
		w.step([SimInput.new()], ai)
		for a in main.actors.size(): main.actors[a].tick(w, w.runners[a], Sim.DT); main.actors[a].show_runner(w, w.runners[a], w.bpos, 1.0, Sim.DT)
		at += 1
		if at < 40 and at % 4 == 0 or at >= 150 and at % 9 == 0:
			cam.current = true; await process_frame; await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(s.x, s.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, s), Vector2i(n % 4 * s.x, n / 4 * s.y)); n += 1
	sheet.save_png("res://shots/over_%s_%d.png" % [place, int(side)]); quit()
