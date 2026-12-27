extends SceneTree
## Every goal celebration. With a window: pictures (tests/g.sh party.gd). Without: they gather, the replay shows the goal, a click skips ahead, and everyone's calm for the face-off.
var main: Node3D
var fails := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, info := "") -> void:
	fails += int(not ok); print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, info])
func _go() -> void:
	main.save_settings = false; seed(6); main.opt.replay = true
	for k in 5: await process_frame
	var pic := DisplayServer.get_name() != "headless"; var press := {"now": false}; var kinds: Array = Actor.fun.scorer.duplicate(); var near := 0; var all := 0
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.brain.everyone = true
	main.scripted = func(g: Sim) -> SimInput:
		var i: SimInput = main.brain.out[g.ctrl0].copy() if main.brain.out.size() > g.ctrl0 and g.ctrl0 >= 0 else SimInput.new()
		if press.now: i.wrist = true; press.now = false
		return i
	var g: Sim = main.sim; g.m.r.mercy = 99
	for n in kinds.size():
		while not g.m.live(): await physics_frame
		for t in 80: await physics_frame
		while not g.m.live(): await physics_frame
		var q: Runner = g.runners[n % 5]; var s := q.att
		q.pos = Vector2(21.0 * s, (n % 3 - 1) * 2.0); q.face = 0.0 if s > 0 else PI; q.st = Sim.St.RUN; g.free_ball(null); g.shot_by = q.idx; g.last_by = q.idx; g.last_team = q.team; g.last_touch = "broom"; g.m.offs = [false, false]
		for o: Runner in g.runners:
			o.crease_early = false
			if o != q and not o.out: o.pos = Vector2((8.0 + 2.0 * o.job) * s, o.job * 3.5 - 7.0); o.st = Sim.St.RUN
		var said := g.events.size(); g.bpos = Vector3(27.2 * s, 0.2, 0.0); g.m.in_net(g, s)
		if g.m.why != "goal": check("goal counted", false, g.m.why); continue
		for e: Dictionary in g.events.slice(said): main._react(e.type, e.power, e.who)
		main.actors[q.idx].start_party(kinds[n]); g.events.clear()
		for t in (150 if not pic else 135): await physics_frame
		for o: Runner in g.runners:
			if o.team == q.team and o != q and not o.out and not o.lying(): all += 1; near += int(o.pos.distance_to(q.pos) < 3.0)
		if pic:
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/c_%s.png" % kinds[n])
		if main._replay >= 0.0: check("the celebration gets its time", false, kinds[n])
		if n % 2 == 0: press.now = true
		var t := 0
		while main._replay < 0.0 and t < 200: t += 1; await physics_frame
		if n % 2 == 0: check("a click goes on to the replay", t < 5, "%d ticks" % t)
		var in_it := false
		for f: Dictionary in main._tape: in_it = in_it or absf(f.b.x) > 26.9
		check("the replay has the goal in it: " + kinds[n], main._replay >= 0.0 and in_it, "%d ticks long" % main._tape.size())
		await physics_frame; press.now = true; t = 0
		main._stop_replay()
		while g.m.phase == Match.Ph.STOP and t < 200: t += 1; await physics_frame
		check("then straight to the face-off", t < 40, "%d ticks" % t)
		await physics_frame
		if main.actors.any(func(a: Actor) -> bool: return a.cheer > 0.0 or a.glum or a.party != ""): check("everyone's calm again", false)
	check("teammates come over", near > all * 0.5, "%d of %d" % [near, all])
	print("PARTY: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails); quit(int(fails > 0))
