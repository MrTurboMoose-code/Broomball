extends SceneTree
## Fights: how one starts, punching, ducking and dodging, how it ends, and how often somebody who only mashes punch wins. Pictures with a window: tests/g.sh fight.gd
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func game(seed_value := 7, more := {}) -> Sim:
	var r: Dictionary = main.rules.duplicate(); r.merge(more, true)
	var w := Match.create(main.defaults, r, main.teams[0], main.teams[2], seed_value)
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.ctrl0 = 0
	for p: Runner in w.runners:
		if not p.out: p.pos = Vector2(-12.0 + p.idx, -9.0 if p.team == 0 else 9.0); p.vel = Vector2.ZERO
	w.bpos = Vector3(-15, 0.073, 0); w.bvel = Vector3.ZERO
	return w
func press(how := "") -> SimInput:
	var i := SimInput.new(); i.wrist = how == "punch"; i.shield = how == "duck"; i.poke = how == "dodge"; return i
func blank(w: Sim) -> Array[SimInput]:
	var o: Array[SimInput] = []
	for p in w.runners: o.append(SimInput.new())
	return o
## Fists up between player 0 and player 6, past the squaring up.
func bout(seed_value := 7) -> Sim:
	var w := game(seed_value); w.runners[0].pos = Vector2(1, 1); w.runners[6].pos = Vector2(2, 1); w.m._anger(w, w.runners[0], 1.0)
	w.step([press()], blank(w))
	while w.m.fight.on and not w.m.fight.ready(w.m.r): w.step([press()], blank(w))
	return w
func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	var part := "all"
	for x in OS.get_cmdline_user_args():
		if x.begins_with("part="): part = x.get_slice("=", 1)
	if part in ["all", "moves"]: moves()
	if part in ["all", "began"]: began_by()
	if part in ["all", "mash"]: mash()
	if DisplayServer.get_name() != "headless" and part in ["all", "pictures"]: await pictures()
	print("FIGHT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
func moves() -> void:
	var w := bout(); var f := w.m.fight
	check("somebody who's after you gets to you: brooms down, play stops", f.on and w.m.phase == Match.Ph.STOP and f.a == 0 and f.b == 6)
	check("  they stand face to face", absf(w.runners[0].pos.distance_to(w.runners[6].pos) - float(w.m.r.fight.apart)) < 0.05, "%.2f m" % w.runners[0].pos.distance_to(w.runners[6].pos))
	w.step([press("punch")], blank(w))
	for k in 20: w.step([press()], blank(w))
	check("a punch lands", f.sides[1].left < 1.0 and f.sides[1].left > 0.85, "%.3f" % f.sides[1].left)
	for how: String in ["duck", "dodge"]:
		w = bout(); f = w.m.fight
		for k in 30:
			var ai := blank(w); ai[6].wrist = k == 0; w.step([press(how if k >= 2 and (how == "duck" or k == 2) else "")], ai)
		check("%s and it goes past" % how, f.sides[0].left == 1.0 and f.sides[1].slow_t > 0.0 and f.sides[0].open_t > 0.0)
		for k in 10: w.step([press()], blank(w))
		var one: float = f.sides[1].left; w.step([press("punch")], blank(w))
		for k in 16: w.step([press()], blank(w))
		check("  and the next punch counts for more", one - f.sides[1].left > 0.12, "%.3f" % (one - f.sides[1].left))
	w = bout(); var most := 0.0
	for k in 200: w.step([press("duck")], blank(w)); most = maxf(most, w.m.fight.sides[0].do_t if w.m.fight.sides[0].do == Fight.Do.DUCK else 0.0)
	check("nobody can stay down", most > 0.5 and most < 0.8, "%.2f seconds" % most)
	var b := StreamPeerBuffer.new(); w.step([press("punch")], blank(w)); Pack.put_game(b, w); var v := game(); b.seek(0); Pack.take_game(b, v)
	check("a friend online sees the same", v.m.fight.on and v.m.fight.a == 0 and v.m.fight.b == 6 and absf(v.m.fight.sides[1].left - w.m.fight.sides[1].left) < 0.01 and v.m.fight.sides[0].do == w.m.fight.sides[0].do, "%d bytes" % b.get_size())
	for k in 60:
		var hits := blank(w); hits[6].wrist = k == 0; w.step([press("punch" if k == 40 else "")], hits)
	w.m.fight.sides[1].left = 0.0; w.m.score = [1, 1] as Array[int]; w.step([press()], blank(w)); var secs := 0.0; var from := w.runners[6].pos
	check("the last punch: it's still on, and they're going down", w.m.fight.on and w.m.fight.ko >= 0 and w.m.fight.won == 0 and w.runners[6].st == Sim.St.DOWN)
	b = StreamPeerBuffer.new(); Pack.put_game(b, w); v = game(); b.seek(0); Pack.take_game(b, v)
	check("  a friend online sees the same one", v.m.fight.ko == w.m.fight.ko and v.m.fight.won == 0 and v.runners[6].fell == Runner.Fell.PUNCH)
	while w.m.fight.on and secs < 9.0: w.step([press("punch")], blank(w)); secs += Sim.DT
	check("  there's time to see it, and they slide", secs > 3.0 and secs < 5.0 and from.distance_to(w.runners[6].pos) > 0.7, "%.1f seconds, %.1f m" % [secs, from.distance_to(w.runners[6].pos)])
	check("one goes down, five minutes each", not w.m.fight.on and w.runners[6].st == Sim.St.DOWN and w.m.also.size() == 2 and w.m.why == "fighting")
	for k in 200: w.step([press()], blank(w))
	check("  both in the box, and it goes on with a face-off", w.runners[0].out and w.runners[6].out and w.m.pens.size() == 2 and w.m.pens[0].big and w.m.phase in [Match.Ph.DRAW, Match.Ph.PLAY], str(w.m.pens))
	w = bout(); secs = 0.0                            # only ducking: nothing for them (playtest, R51)
	while w.m.fight.on and secs < 30.0:
		var ai := blank(w); ai[6].wrist = int(secs * 60.0) % 12 == 0; w.step([press("duck" if int(secs) % 3 == 0 else "")], ai); secs += Sim.DT
	check("never threw a punch: only the other one pays", w.m.also.size() == 1 and w.m.also[0].who == 6, str(w.m.also))
	check("  and the screen says so", main.hud.fight_words(w.m) == (main.text.fight_line_one as String).format({"n": 5, "team": w.m.teams[1].short}), main.hud.fight_words(w.m))
	for k in 260: w.step([press()], blank(w))
	check("  they play on, the other one sits", not w.runners[0].out and w.runners[6].out, str(w.m.pens))
	w = bout()
	for k in 60 * 18: w.step([press()], blank(w))
	check("nobody punches: the referees step in, and nobody pays", not w.m.fight.on and w.m.phase != Match.Ph.STOP and w.m.pens.is_empty())
	w = game(7, {"fights": false}); w.runners[0].pos = Vector2(1, 1); w.runners[6].pos = Vector2(2, 1); w.m._anger(w, w.runners[0], 1.0); w.step([press()], blank(w)); check("switched off: none", not w.m.fight.on)
func began_by() -> void:
	var w: Sim
	# --- the real way in: run over a goalie who has the ball, with the computer playing
	var began := 0; var tries := 30
	for n in tries:
		w = game(n + 1); var g: Goalie = w.goalies[1]; g.pos = Vector2(25.6 * g.side, 0); w.bpos = Vector3(g.pos.x, 0.073, 0)
		for p: Runner in w.runners:
			if not p.out: p.pos = Vector2((14.0 + p.idx % 5 * 1.4) * g.side, -5.0 + p.idx)
		w.runners[0].pos = g.pos - Vector2(1.7 * g.side, 0); g._hold(w); var br := Brain.new(main.skills.medium, main.skills.medium, n)
		for k in 60 * 12:
			var i := SimInput.new(); i.move = Vector2(g.side, 0); i.aim = i.move; i.wrist = k == 18      # not sooner: just after they get it that is a shot (D203)
			if k > 32: i = SimInput.new()
			w.step([i], br.think(w))
			if w.m.fight.on: began += 1; break
	check("hit a goalie who has it: usually a fight, not always", began > tries * 0.4 and began < tries, "%d of %d" % [began, tries])
func mash() -> void:
	var w: Sim
	# --- somebody who only mashes punch, six a second
	for lv: String in ["easy", "medium", "hard"]:
		var won := 0; var long := 0.0; var left := 0.0; var games := 60
		for n in games:
			w = bout(n * 31 + 5); var br := Brain.new(main.skills[lv], main.skills[lv], n + 9); var k := 0
			while w.m.fight.on and w.m.fight.ko < 0:
				w.step([press("punch" if k % 10 == 0 else "")], br.think(w)); k += 1
			won += int(w.m.fight.won == 0); long += k / 60.0; left += w.m.fight.sides[0].left
		var share := won * 100.0 / games
		check("mashing punch on %s" % lv, share >= {"easy": 85.0, "medium": 60.0, "hard": 25.0}[lv] and share <= {"easy": 100.0, "medium": 95.0, "hard": 75.0}[lv], "wins %.0f%%, %.1f seconds" % [share, long / games])
func pictures() -> void:
	main.opt.replay = false; main.opt.scenes = false
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.menu.close()
	var how := [""]; main.scripted = func(_g: Sim) -> SimInput: var i := press(how[0]); how[0] = "" if how[0] != "duck" else "duck"; return i
	while not main.sim.m.live() or main.sim.m.let_go < 1.0: await physics_frame
	var g: Sim = main.sim; g.ctrl0 = 1; g.runners[1].pos = Vector2(8, 2); g.runners[6].pos = Vector2(9, 2.3); g.runners[1].has_ball = false; g.free_ball(null); g.bpos = Vector3(-10, 0.07, 0)
	g.m._anger(g, g.runners[1], 1.0)
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8); var n := 0
	for s: Array in [["", 14], ["", 75], ["punch", 9], ["duck", 14], ["", 30], ["dodge", 11], ["", 30], ["end", 20], ["", 80]]:
		if s[0] == "end": g.m.fight.sides[1].left = 0.01; how[0] = "punch"
		else: how[0] = s[0]
		for k: int in s[1]: await physics_frame
		await process_frame; await RenderingServer.frame_post_draw
		var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); i.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(i, Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360)); n += 1
	sheet.save_png("res://shots/fight.png")
	# one punch, close up, picture by picture
	main.start_game(); main.menu.close(); while not main.sim.m.live() or main.sim.m.let_go < 1.0: await physics_frame
	g = main.sim; g.ctrl0 = 1; g.free_ball(null); g.runners[1].pos = Vector2(8, 2); g.runners[6].pos = Vector2(9, 2.0); g.m._anger(g, g.runners[1], 1.0); how[0] = ""
	for k in 90: await physics_frame
	sheet = Image.create(1920, 960, false, Image.FORMAT_RGB8); main.set_physics_process(false)      # the game stands still, and each moment is set by hand
	for k in 8:
		var s: Fight.Boxer = g.m.fight.sides[0]; var o: Fight.Boxer = g.m.fight.sides[1]
		s.fist = k / 4; o.do = Fight.Do.GUARD; s.do = Fight.Do.PUNCH; s.do_t = [0.03, 0.08, 0.14, 0.24][k % 4]; o.hurt_t = [0.0, 0.0, 0.22, 0.10][k % 4]; s.hurt_t = 0.0
		if k == 7: s.do = Fight.Do.GUARD; o.do = Fight.Do.PUNCH; o.do_t = 0.14; s.do = Fight.Do.DUCK
		if k == 3: s.do = Fight.Do.DODGE; s.do_t = 0.18; o.do = Fight.Do.PUNCH; o.do_t = 0.14; o.hurt_t = 0.0
		for j in 12: await process_frame
		await RenderingServer.frame_post_draw
		var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); var u := i.get_height()
		i = i.get_region(Rect2i(i.get_width() / 2 - u / 2, u / 8, u, u)); i.resize(480, 480, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(i, Rect2i(0, 0, 480, 480), Vector2i(k % 4 * 480, k / 4 * 480))
	sheet.save_png("res://shots/fight_punch.png")
