extends "res://tests/like_solo.gd"
## The cutscenes online: both see them, either can skip the first one, and the game goes on for both.
## Two copies: ... -s tests/scenes_net.gd -- --no-settings --scenes --no-helper --port=24812 to=127.0.0.1:24812 host  (and the same with join)
func _go() -> void:
	main.opt.replay = false
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	if mode == "host":
		main.opt.side = side; main.opt.minutes = 5; main.menu.open("host")
		await until(func() -> bool: return main.net and main.net._friend, 1200)
		main.net.start_match()
	else:
		main.menu.open("online")
		for k in 12:
			if main.net == null: main.menu._code.text = to; main.menu._join()
			await ticks(60)
			if main.net and main.net.playing: break
	await until(func() -> bool: return main.net and main.net.playing)
	check("sees the opening", main.scene != null and main.scene.kind == "start")
	await ticks(90); check("nothing moves yet", main.sim.tick == 0, str(main.sim.tick))
	if mode == "join":
		main.skip_scene(); check("the guest asks, the host decides", main.scene != null)
	var n := await until(func() -> bool: return main.scene == null, 240); check("the guest skips it for both", n >= 0, "%d ticks" % n)
	n = await until(func() -> bool: return main.sim.tick > 30, 300); check("and the game goes", n >= 0)
	# a penalty with somebody hurt: both see the same scenes, and the guest can skip them
	if mode == "host":
		await until(func() -> bool: return main.sim.m.live()  and main.officials._let_go > 0.7, 900); var w: Sim = main.sim; w.m.hurt_who = 7; w.touch(w.runners[1], "broom"); w.m.foul(w, w.runners[1], "boarding", w.runners[7]); var ev := w.events.duplicate(); w.events.clear(); main.after_step(ev)
	n = await until(func() -> bool: return main.scene != null and main.scene.kind == "call", 1200); check("both see the injury and the call", n >= 0 and main.scene.shots.size() == 4 and int(main.scene.info.who) == 1 and int(main.scene.info.hurt) == 7 and main.scene.info.kind == "boarding", "%d ticks" % n)
	await ticks(60)
	if mode == "join": main.skip_scene()
	n = await until(func() -> bool: return main.scene == null, 200); check("the guest can skip it for both", n >= 0, "%d ticks" % n)
	n = await until(func() -> bool: return main.sim.m.live(), 600); check("and play goes on", n >= 0)
	if mode == "host":
		await ticks(60); var g: Match = main.sim.m; g.score[0] = 2; g.phase = Match.Ph.PLAY; g.half = 2; g.clock = 0.05
	n = await until(func() -> bool: return main.scene != null and main.scene.kind == "end", 1500); check("sees the ending", n >= 0)
	await ticks(40)
	if mode == "join": main.skip_scene(); check("skips their own", main.scene == null and main.hud.over())
	else: check("the friend's skip leaves mine alone", main.scene != null); await ticks(60); main.net.start_match()
	n = await until(func() -> bool: return main.scene != null and main.scene.kind == "start", 600); check("a rematch opens again", n >= 0 and not main.hud.over())
	n = await until(func() -> bool: return main.scene == null, 1000); check("and runs to its end on both", n > 300, "%d ticks" % n)
	n = await until(func() -> bool: return main.sim.tick > 60, 400); check("and the game goes", n >= 0)
	await ticks(60 if mode == "host" else 20)
	print("SCENES ONLINE %s: %s" % [mode, "ALL PASSED" if bad == 0 else "%d FAILED" % bad]); quit(int(bad > 0))
