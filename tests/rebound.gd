extends SceneTree
## A ball coming off the goalie or the boards and one swing at it: how far is the broom, as it's drawn, from the ball when it's hit? (playtest, R46: "about 50cm away but I still hit it")
## tests/h.sh rebound.gd [n=500] [seed=1] [show]
var bad := 0
func arg(k: String, or_else: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return or_else
func check(what: String, ok: bool, more := "") -> void: print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var tries := int(arg("n", "500")); var gaps := {}; var all: Array[float] = []; var hits := 0; var far := []
	var rng := RandomNumberGenerator.new(); rng.seed = int(arg("seed", "1"))
	for n in tries:
		var left := n % 2 == 1; var kind: String = ["wrist", "half", "pass", "wrist"][n % 4]
		var g := Sim.new(Sim.load_balance(), 3 + n); g.rpos = Vector2.ZERO; var p: Runner = g.runners[0]; p.hand = -1.0 if left else 1.0; p.side = 0.6 * p.hand; p.face = 0.0; p.pos = Vector2.ZERO
		var a := Actor.new(Color.BLUE, Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "L" if left else "R", "height": 178, "weight": 82, "body": "m"}; a.fig.called = "A B"; root.add_child(a)
		var by := Vector2.from_angle(rng.randf_range(-1.6, 1.6)) * rng.randf_range(0.2, 2.0); var fast := rng.randf_range(2.0, 11.0); var way := Vector2.from_angle(rng.randf_range(0.0, TAU))      # it goes past this spot, this way, at the moment of the press
		var early := rng.randf_range(-0.05, 0.12); var going := Vector2(rng.randf_range(0.0, 5.0), 0.0); var high := rng.randf_range(0.073, 0.4) if n % 3 == 0 else 0.073
		p.vel = going
		var at := by - way * fast * (0.35 + early) + going * 0.35
		g.bpos = Vector3(at.x, high, at.y); g.bvel = Vector3(way.x * fast, 0.0, way.y * fast); g.free_ball(null)
		var pics: Array = []; var had := g.touches; var struck := -1; var was := {}
		for k in 60:
			var i := SimInput.new(); i.aim = Vector2(1, 0); i.move = Vector2(going.x / 7.0, 0.0)
			if k < 21: p.lost_t = 0.05                       # it's a rebound: nobody has it yet
			i.windup = kind == "half" and k >= 9 and k < 21
			if k == 21:
				if kind == "wrist": i.wrist = true
				elif kind == "half": i.release_shot = true
				else: i.pass_power = 0.5
			var mid_swing := p.swing_kind != "" or k == 21
			a.remember(p); g.step([i], [i] as Array[SimInput]); a.tick(g, p, 1.0 / 60.0); a.show_runner(g, p, g.bpos, 1.0, 1.0 / 60.0)
			var h: Transform3D = a.fig.transform * a.fig._head.transform
			pics.append([g.bpos, h * Vector3(0, 0.10, 0), h * Vector3(0, -0.07, 0)])
			if struck < 0 and k >= 21 and g.touches != had and g.last_touch == "broom":
				if mid_swing and p.swing_kind == "" and a.swing in ["wrist", "half", "pass", "air"]: struck = k; was = {"rel": Vector2(pics[-2][0].x, pics[-2][0].z) - p.pos, "fast": fast}
				else: break
			had = g.touches
			if struck >= 0 and k >= struck + 2: break
		if struck >= 0:
			var gap := 9.0
			for k in range(maxi(struck - 2, 0), mini(struck + 2, pics.size() - 1)):
				for t: float in [0.0, 0.25, 0.5, 0.75]:
					var b := (pics[k][0] as Vector3).lerp(pics[k + 1][0], t); var c := (pics[k][1] as Vector3).lerp(pics[k + 1][1], t); var e := (pics[k][2] as Vector3).lerp(pics[k + 1][2], t)
					gap = minf(gap, b.distance_to(Geometry3D.get_closest_point_to_segment(b, c, e)) - 0.13)
			hits += 1; all.append(gap)
			if not gaps.has(kind): gaps[kind] = []
			gaps[kind].append(gap)
			if gap > 0.12: far.append([gap, kind, "%.2f m off at %.0f deg, %.1f m/s, %.2f up" % [was.rel.length(), rad_to_deg(was.rel.angle()), was.fast, high]])
		a.queue_free()
		if n % 50 == 49: await process_frame
	all.sort(); far.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	if "show" in OS.get_cmdline_user_args():
		for f: Array in far.slice(0, 25): print("   %.0f cm  %s  %s" % [f[0] * 100, f[1], f[2]])
	var over := func(x: float) -> float: return 100.0 * all.filter(func(v: float) -> bool: return v > x).size() / maxf(all.size(), 1.0)
	print("%d of %d swings hit it; gap: half under %.0f cm, over 15 cm %.0f%%, over 30 cm %.0f%%, over 45 cm %.0f%%, worst %.0f cm" % [hits, tries, all[all.size() / 2] * 100, over.call(0.15), over.call(0.30), over.call(0.45), all[-1] * 100])
	check("hardly ever a broom that's nowhere near", over.call(0.30) < 2.0 and all[-1] < 0.5)
	check("mostly right on it", over.call(0.15) < 8.0)
	print("REBOUND: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
