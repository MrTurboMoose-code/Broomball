extends "res://tests/phone.gd"
## Simple controls: what happens by itself, and that it's all off when it's switched off. -s tests/easy.gd -- --no-settings --phone part=a|b (b = one thumb plays for a while)
func foe_at(p: Runner, by: Vector2) -> Runner:
	var q: Runner = (main.sim as Sim).runners.filter(func(r: Runner) -> bool: return r.team != p.team and not r.out)[0]
	q.pos = p.pos + by; q.vel = Vector2.ZERO; q.st = Sim.St.RUN
	return q


func did(what: String, n: int) -> bool:
	return await until(func() -> bool: return main.controls.easy != null and main.controls.easy.did.has(what), n) >= 0


## Every one of them once: {what: did it happen}
func all_of_them() -> Dictionary:
	var g: Sim = main.sim; var out := {}
	# a ball coming down on them, and one going over
	for what: String in ["down", "over"]:
		var p: Runner = await give(false)
		g.touch(foe_at(p, Vector2(-9, 9)), "broom"); g.shot_live = false
		g.m._zone = signf(p.pos.x + 4.0 * p.att); g.m.kept = -1
		g.bpos = Vector3(p.pos.x + 4.0 * p.att, 2.0 if what == "over" else 1.6, p.pos.y); g.bvel = Vector3(-9.0 * p.att, 3.6 if what == "over" else 1.6, 0)
		out[what] = await until(func() -> bool: return g.events.any(func(e: Dictionary) -> bool: return e.type == ("jump" if what == "over" else "hand")), 60) >= 0
	# somebody carrying it past: a poke
	var p: Runner = await give(false)
	var q := foe_at(p, Vector2(1.5 * p.att, 0.2)); q.face = p.face + PI
	g.free_ball(null); g.bpos = Vector3(p.pos.x + 0.9 * p.att, 0.073, 0.1); g.bvel = Vector3.ZERO; q.has_ball = true; g.carrier = q.idx
	out.poke = await did("poke", 50)
	# far from the ball, with a teammate beside it
	p = await give(false)
	var mate: Runner = g.runners.filter(func(r: Runner) -> bool: return r.team == p.team and r != p and not r.out)[0]
	mate.pos = Vector2(-14.0 * p.att, 1)                     # not so close that they simply pick it up: then you're always them
	var was := g.ctrl0
	out.change = await until(func() -> bool: return g.ctrl0 != was or g.carrier >= 0, 40) >= 0 and g.carrier < 0
	# with the ball and somebody on them
	p = await give()
	main.controls.side_pref = 1.0
	var by := p.right() * p.hand
	foe_at(p, by * 1.4)
	out.side = await until(func() -> bool: return main.controls.side_pref < 0.0, 20) >= 0
	out.shield = await did("shield", 20)
	return out


func _go() -> void:
	if not look:
		root.mode = Window.MODE_WINDOWED; root.size = Vector2i(1560, 720)
	await ticks(5)
	t = main.hud.touch
	main.opt.contact = "none"; main.opt.replay = false; main.opt.skill = "easy"
	for a in OS.get_cmdline_user_args(): if a.begins_with("seed="): seed(int(a.substr(5)))
	main.start_game()
	var g: Sim = main.sim
	g.m.r.injuries = false; g.m.r.break_chance = 0.0
	finger(9, Vector2(700, 300), true); await ticks(2); finger(9, Vector2(700, 300), false)
	if "part=b" in OS.get_cmdline_user_args():
		await one_thumb(); return
	await give(); await ticks(int(float(g.m.r.draw_calm) * 60.0) + 10)      # whoever won the face-off can't press anything for a moment
	await give()
	check("three round buttons", t._spots.keys().filter(func(k: String) -> bool: return t._spots[k][1] > 31.0) == ["shoot", "pass", "flip"], str(t._spots.keys()))
	await snap("simple_ball")
	await give(false)
	check("without the ball the third one dives", t._means("flip") == "dive")
	await snap("simple_none")
	await tap("flip"); check("  and it does", await until(func() -> bool: return g.runners[g.ctrl0].st == Sim.St.DIVE, 20) >= 0)
	main.hud.toggle_pause(); await process_frame; await process_frame; await snap("simple_help"); main.hud.toggle_pause()
	var on: Dictionary = await all_of_them()
	for k: String in on: check("by itself: " + k, on[k])
	main.opt.easy = false
	main.controls.easy.did.clear()
	await ticks(3)
	check("switched off: six buttons again", t._spots.has("kick") and t._spots.has("low") and t._spots.has("side"))
	var off: Dictionary = await all_of_them()
	for k: String in off: check("switched off, nothing by itself: " + k, not off[k])
	main.opt.easy = true
	g.m.r.stay = 2                                           # staying as one player
	var p: Runner = await give(false)
	for r: Runner in g.runners:
		if r.team == p.team and r != p and not r.out: r.pos = Vector2(-18.0 * p.att, r.idx)
	var was := g.ctrl0
	await ticks(60)
	check("staying as one player: it never changes who you are", g.ctrl0 == was)
	g.m.r.stay = -1
	done()


func done() -> void:
	print("EASY: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad))
	quit(int(bad > 0))


## A minute and a half with one thumb: how often does it do something?
func one_thumb() -> void:
	var g: Sim = main.sim
	var n := {}; var live := 0
	finger(0, Vector2(200, 500), true)
	for k in 5400:
		if g.m.live() and g.ctrl0 >= 0:
			live += 1
			var to: Vector2 = (g.ball2() - g.runners[g.ctrl0].pos).limit_length(1.0) * main.flip
			if k % 6 == 0: slide(0, Vector2(200, 500) + Vector2(to.y, -to.x) * 70.0)
			for w: String in main.controls.easy.did: n[w] = n.get(w, 0) + 1
		await physics_frame
		if main.sim != g: break
	finger(0, Vector2(200, 500), false)
	var mins := live / 3600.0
	print("one thumb, per minute of play: ", n.keys().map(func(w: String) -> String: return "%s %.1f" % [w, n[w] / mins]))
	check("it doesn't keep changing player", n.get("switch", 0) / mins < 20.0)
	done()
