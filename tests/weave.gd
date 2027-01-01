extends SceneTree
## Stickhandling from side to side (playtest, R47): walking about two taps a second and 40 to 50 cm across, slower when running, not at all standing still or sprinting.
## The broom goes over the ball, never through it, and is there when it's tapped. Never lost by itself while steering about, and shots and passes still go. Only in practice.
## tests/h.sh weave.gd
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	for hand: float in [1.0, -1.0]:
		for c: Array in [["stand", 0.0, false], ["walk", 0.4, false], ["jog", 1.0, false], ["sprint", 1.0, true]]:
			var g := Sim.new(Sim.load_balance(), 3); g.rpos = Vector2(-24, 0); g.bpos = Vector3(-23.2, 0.073, 0.3 * hand); var p: Runner = g.runners[0]; p.hand = hand; p.side = 0.6 * hand
			var a := Actor.new(Color.BLUE, Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "R" if hand > 0 else "L", "height": 186, "weight": 84, "body": "m"}; root.add_child(a)
			var taps := 0; var was := g.touches; var lo := 9.0; var hi := -9.0; var far := 0.0; var into := 0.0; var weaves := 0; var secs := 0; var out := 0
			for n in 420:
				var i := SimInput.new(); i.aim = Vector2(1, 0); i.move = Vector2(c[1], 0); i.sprint = c[2]
				a.remember(p); g.step(i); a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT)
				if p.pos.x > 20.0: break
				if c[0] == "sprint" and p.winded: break
				if n < 90: was = g.touches; continue
				secs += 1; out += int(not p.has_ball)
				if g.touches != was: taps += 1; was = g.touches; if p.weave_len > 0.0: far = maxf(far, a.fig.touch_gap)
				if p.weave_len > 0.0: weaves += 1; into = minf(into, a.fig.touch_gap)
				var z := (g.ball2() - p.pos).dot(p.right()); lo = minf(lo, z); hi = maxf(hi, z)
			var per := taps * 60.0 / maxf(secs, 1); var wide := hi - lo; var how := "%.1f taps a second, %.0f cm across, broom at most %.1f cm off at a tap and %.1f cm into the ball" % [per, wide * 100, far * 100, -into * 100]
			var ok := out == 0
			match c[0]:
				"stand": ok = ok and weaves == 0 and wide < 0.04
				"walk": ok = ok and per > 1.6 and per < 2.6 and wide > 0.38 and wide < 0.55
				"jog": ok = ok and per > 1.0 and per < 1.9 and wide > 0.22 and wide < 0.45
				"sprint": ok = ok and weaves == 0
			check("%s, %s" % [c[0], "right" if hand > 0 else "left"], ok and far < 0.05 and into > -0.025, how); a.queue_free()
	var lost := 0; var some := 0; var all := 0; var worst := 0.0
	for sd in 20:                                            # steering about at any speed
		var g := Sim.new(Sim.load_balance(), sd); var rng := RandomNumberGenerator.new(); rng.seed = sd; g.rpos = Vector2.ZERO; g.bpos = Vector3(0.8, 0.073, 0.3); var p: Runner = g.runners[0]; var mv := Vector2.RIGHT; var aim := Vector2.RIGHT; var had := false
		for n in 1200:
			if n % 40 == 0: mv = Vector2.from_angle(mv.angle() + rng.randf_range(-1.6, 1.6)) * [0.0, 0.35, 0.7, 1.0][rng.randi() % 4] if n % 80 else Vector2.from_angle((-p.pos).angle()); aim = Vector2.from_angle(mv.angle() + rng.randf_range(-0.8, 0.8))
			var i := SimInput.new(); i.move = mv; i.aim = aim; i.sprint = n % 400 > 330; g.step(i); all += 1; some += int(p.has_ball and p.weave_len > 0.0)
			if had and not p.has_ball: lost += 1
			had = p.has_ball
			if had: worst = maxf(worst, g.ball2().distance_to(p.pos))
	check("steering about for %d minutes: it's hardly ever lost" % (all / 3600), lost <= 2 and some > all / 10, "lost %d times, side to side %d%% of the time, at most %.2f m off" % [lost, 100 * some / all, worst])
	for what: String in ["wrist", "pass", "kick", "full"]:
		var good := 0; var fast := 0.0
		for n in 24:                                         # pressed at every moment between two taps
			var g := Sim.new(Sim.load_balance(), n); g.rpos = Vector2(-10, 0); g.bpos = Vector3(-9.2, 0.073, 0.3); var p: Runner = g.runners[0]; var top := 0.0
			for k in 260:
				var i := SimInput.new(); i.move = Vector2(0.4 if n % 2 else 1.0, 0); i.aim = Vector2.RIGHT; var at := k - 90 - n * 2
				match what:
					"wrist": i.wrist = at == 0
					"pass": i.pass_power = 0.6 if at == 0 else -1.0
					"kick": i.kick = at == 0
					"full": i.windup = at >= 0 and at < 40; i.release_shot = at == 40
				g.step(i); if at > 0: top = maxf(top, g.ballv2().length() if not p.has_ball else 0.0)
				if p.pos.x > 18.0: break
			good += int(top > 7.0); fast += top / 24.0
		check("%s goes whenever it's pressed" % what, good == 24, "%d of 24, %.1f m/s" % [good, fast])
	var w := Match.create(Sim.load_balance(), Match.load_rules(), Teams.load_all()[0], Teams.load_all()[1], 4); var sk := Brain.load_skills(); var br := Brain.new(sk.medium, sk.medium, 4); w.human_team = []; var any := false
	for n in 1500:
		w.step([], br.think(w))
		for p: Runner in w.runners: any = any or p.weave_len > 0.0
	check("in games too", any)
	print("WEAVE: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
