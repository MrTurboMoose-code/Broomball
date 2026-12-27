extends SceneTree
## Run: godot --headless --path . -s tests/test_sim.gd      Exits 1 if anything fails.

var bal: Dictionary
var fails := 0


func check(what: String, ok: bool, info: String = "") -> void:
	if not ok:
		fails += 1
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, info])


func fresh(s := 1) -> Sim:
	var g := Sim.new(bal, s)
	g.bpos = Vector3(-20, 0.073, 8)        # out of the way
	return g


func go(x: float, z := 0.0, sprint := false) -> SimInput:
	var i := SimInput.new()
	i.move = Vector2(x, z)
	i.aim = i.move
	i.sprint = sprint
	return i


func run(g: Sim, i: SimInput, secs: float) -> void:
	for k in int(round(secs * 60.0)):
		g.step(i)


func _init() -> void:
	bal = Sim.load_balance()
	# parts can be run on their own, side by side: ... -s tests/test_sim.gd -- running rules
	var want := OS.get_cmdline_user_args()
	for part: String in ["running", "dribbling", "shooting", "moving_shots", "receiving", "rules", "goalie_odds", "fuzz", "boards", "big_swings", "air_balls", "jumps", "dives", "knees", "scoops", "goalie_moves", "people", "solid", "behind_net", "boards_hits", "roof"]:
		if want.is_empty() or part in want:
			call(part)
	print("\n%s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)


func running() -> void:
	print("\n-- running")
	var g := fresh()
	g.rpos = Vector2(-20, 0)
	var ticks := 0
	while g.rvel.length() < 6.6 and ticks < 400:
		g.step(go(1, 0, true)); ticks += 1
	check("speed has to be built up: standing to nearly full sprint in 1.7-2.6 s", ticks > 102 and ticks < 156, "%.2f s" % (ticks / 60.0))
	run(g, go(1, 0, true), 0.5)
	var x := g.rpos.x
	ticks = 0
	while g.rvel.length() > 0.05 and ticks < 300:
		g.step(go(0)); ticks += 1
	check("let go at full sprint: slides 2.8 to 4 m before stopping (playtest, R14)", g.rpos.x - x > 2.8 and g.rpos.x - x < 4.0, "%.2f m, %.2f s" % [g.rpos.x - x, ticks / 60.0])
	var fell := 0
	for s in 20:                           # wild running for 30 s each: nobody ever slips
		g = fresh(s + 1); g.rpos = Vector2(-10, 0)
		for k in 1800:
			if k % 14 == 0: ticks = int(g.rnd() * 628.0)
			g.step(go(cos(ticks * 0.01), sin(ticks * 0.01), true))
			if g.st != Sim.St.RUN: fell += 1; break
	check("nobody ever slips, however wild the turns", fell == 0, "%d of 20" % fell)
	g = fresh(); g.rpos = Vector2(-20, 0)
	run(g, go(1, 0, true), 1.6)
	var w := go(1, 0.2, true); w.windup = true
	run(g, w, 0.8)
	check("winding up at a sprint keeps you up", g.st == Sim.St.RUN and g.windup_t > 0.5)
	g = fresh(); g.rpos = Vector2(-20, 0)
	run(g, go(1, 0, true), 5.0)
	check("a long sprint tires you", g.stamina < 0.1, "%.2f left after 5 s" % g.stamina)
	run(g, go(1, 0, true), 0.6)
	check("run dry and you're back to a jog, sprint held or not", g.runners[0].winded and g.rvel.length() < bal.jog_speed + 0.3, "%.1f m/s" % g.rvel.length())
	g.rpos = Vector2(-25, 0); run(g, go(0.5), 5.0)
	check("easing off brings it back", not g.runners[0].winded and g.stamina > 0.5, "%.2f after 5 s" % g.stamina)
	# full speed past someone standing still: they can't stay with you
	g = fresh(); g.rpos = Vector2(-0.2, 0); g.rvel = Vector2(6.8, 0)
	var q := Runner.new(); q.idx = 1; q.team = 1; q.att = -1.0; q.pos = Vector2(0, 1.5); g.runners.append(q)
	for k in 90:
		g.runners[0].step_body(g, go(1, 0, true))
		var chase := (g.rpos - q.pos).normalized(); q.step_body(g, go(chase.x, chase.y, true))
	check("full speed past a standing defender: well clear 1.5 s later", g.rpos.x - q.pos.x > 4.0, "%.1f m" % (g.rpos.x - q.pos.x))
	# one who was already running back with you does
	g = fresh(); g.rpos = Vector2(-0.2, 0); g.rvel = Vector2(6.8, 0)
	q = Runner.new(); q.idx = 1; q.team = 1; q.att = -1.0; q.pos = Vector2(1.0, 1.5); q.vel = Vector2(5.0, 0); g.runners.append(q)
	for k in 90:
		g.runners[0].step_body(g, go(1, 0, true)); q.step_body(g, go(1, 0, true))
	check("one who read it and was already moving stays close", g.rpos.x - q.pos.x < 1.8, "%.1f m" % (g.rpos.x - q.pos.x))


func dribbling() -> void:
	print("\n-- dribbling")
	for c: Array in [["jog", false, 0.75], ["sprint", true, 1.2]]:
		var g := Sim.new(bal, 3)
		g.rpos = Vector2(-25, 0); g.bpos = Vector3(-24.2, 0.073, 0.3)
		var far := 0.0; var lost := 0; var total := 0.0; var cnt := 0
		for k in 300:
			g.step(go(1, 0, c[1]))
			if k > 60:
				var d := g.ball2().distance_to(g.rpos)
				far = maxf(far, d); total += d; cnt += 1
				if not g.has_ball: lost += 1
		check("%s in a straight line keeps the ball" % c[0], lost == 0, "average gap %.2f m, biggest %.2f m, speed %.1f" % [total / cnt, far, g.rvel.length()])
	for c: Array in [["jogging", false, 0.6, 2], ["sprinting, gentle weave", true, 0.25, 3]]:
		var gone := 0
		for s in 40:
			var g := Sim.new(bal, s * 19 + 2)
			g.rpos = Vector2(-26, 0); g.bpos = Vector3(-25.2, 0.073, 0.3)
			for k in 60 * 6:
				g.step(go(1, c[2] * sin(k * 0.07 + s), c[1]))
				if k > 40 and not g.has_ball: gone += 1; break
		check("%s for 6 s: ball lost in at most %d of 40" % [c[0], c[3]], gone <= c[3], "lost in %d" % gone)
	var pct := {}
	for deg: float in [30.0, 90.0]:
		var gone := 0
		for s in 180:
			var g := Sim.new(bal, s * 19 + 2)
			g.rpos = Vector2(-20, -3); g.bpos = Vector3(-19.2, 0.073, -2.7)
			run(g, go(1, 0, true), 2.2 + s * 0.007)
			var d := Vector2.from_angle(deg_to_rad(deg if s % 2 == 0 else -deg))
			run(g, go(d.x, d.y, true), 1.1)
			if not g.has_ball: gone += 1
		pct[deg] = gone * 100 / 180
	check("sprinting with the ball: a small cut is safe, a 90 is a gamble", pct[30.0] <= 5 and pct[90.0] >= 12 and pct[90.0] <= 90, "lost %d%% and %d%%" % [pct[30.0], pct[90.0]])
	var soonest := 9.0
	for s in 40:
		var g := Sim.new(bal, s * 19 + 2)
		g.rpos = Vector2(-26, 0); g.bpos = Vector3(-25.2, 0.073, 0.3)
		for k in 360:
			g.step(go(1, 0.8 * sin(k * 0.07 + s), true))
			if k > 40 and not g.has_ball: soonest = minf(soonest, k / 60.0); break
	check("a hard slalom at a sprint lasts at least 1.5 s", soonest >= 1.5, "soonest %.1f s" % soonest)
	var lost_jog := 0; var lost_sprint := 0
	for s in 40:
		for sp in 2:
			var g := Sim.new(bal, s * 77 + 5)
			g.rpos = Vector2(-10, 0); g.bpos = Vector3(-9.2, 0.073, 0.3)
			run(g, go(1, 0, sp == 1), 1.2 + s * 0.01)
			run(g, go(-1, 0.2, sp == 1), 0.8)
			if not g.has_ball:
				if sp == 1: lost_sprint += 1
				else: lost_jog += 1
	check("turning right around keeps the ball", lost_jog <= 2 and lost_sprint <= 8, "lost %d of 40 jogging, %d of 40 sprinting" % [lost_jog, lost_sprint])
	lost_jog = 0
	for s in 40:
		var g := Sim.new(bal, s * 31 + 9)
		g.rpos = Vector2(-10, 0); g.bpos = Vector3(-9.2, 0.073, 0.3)
		run(g, go(1), 1.0 + s * 0.01)
		run(g, go(0, 1), 1.0)
		if not g.has_ball: lost_jog += 1
	check("a 90 degree turn at a jog keeps the ball", lost_jog <= 3, "lost %d of 40" % lost_jog)


func carry(sprint: bool, s: int) -> Sim:
	var g := Sim.new(bal, s)
	g.rpos = Vector2(-10, 0); g.bpos = Vector3(-9.2, 0.073, 0.3)
	run(g, go(1, 0, sprint), 1.2 + s * 0.013)
	return g


func moving_shots() -> void:
	print("\n-- shooting on the run")
	for c: Array in [["drive", 0.3], ["full drive", 0.6]]:
		for sp: bool in [false, true]:
			var hit := 0
			for s in 40:
				var g := carry(sp, s)
				var i := go(1, 0.2, sp); i.windup = true
				run(g, i, c[1])
				i.windup = false; i.release_shot = true
				g.step(i); i = go(1)
				for k in 14:
					g.step(i)
				if g.last_shot_kmh > 0.0: hit += 1
			check("%s while %s connects" % [c[0], "sprinting" if sp else "jogging"], hit >= 38, "%d of 40" % hit)
	var kept := 0
	for s in 40:
		var g := carry(false, s)
		run(g, go(0), 1.0)
		if g.has_ball: kept += 1
	check("stopping from a jog keeps the ball", kept >= 36, "%d of 40" % kept)


func shoot(kind: String, from: Vector2, aim: Vector2, s: int, power := 0.5) -> Sim:
	var g := Sim.new(bal, s)
	g.rpos = from
	g.bpos = Vector3(from.x + 0.8, 0.073, from.y + 0.3)
	run(g, go(0), 0.3)
	var i := SimInput.new()
	i.aim = aim
	if kind == "half" or kind == "full":
		i.windup = true
		run(g, i, 0.3 if kind == "half" else 0.6)
		i.windup = false; i.release_shot = true
	elif kind == "wrist": i.wrist = true
	elif kind == "flip": i.flip_power = power
	elif kind == "pass": i.pass_power = power
	elif kind == "kick": i.kick = true
	g.step(i)
	return g


func shooting() -> void:
	print("\n-- shots and passes")
	for k: String in ["wrist", "half", "full", "pass", "kick", "flip"]:
		var g := shoot(k, Vector2(-15, 0), Vector2.ZERO, 4)
		var top := 0.0; var high := 0.0; var x0 := g.bpos.x; var at := 0.0
		for w in 60 * 3:
			g.step(go(0))
			top = maxf(top, g.bvel.length()); high = maxf(high, g.bpos.y)
			if at == 0.0 and g.bpos.x > x0 + 15.0: at = g.bvel.length()
		check("%s leaves the broom" % k, top > 7.0, "%.0f km/h at first, %.0f km/h after 15 m, highest %.1f m" % [top * 3.6, at * 3.6, high])
	var s := Sim.new(bal, 1)
	for c: Vector3 in [Vector3(27, 1.3, 0.9), Vector3(27, 0.1, -0.9)]:
		var from := Vector3(17, 0.1, 4)
		var v := s.velocity_to(from, c, 22.0)
		s.bpos = from; s.bvel = v; s.gpos = Vector2(27, 12); s.has_ball = false; s.rpos = Vector2(-20, 0)
		var miss := 9.0
		for w in 400:
			s._step_ball(Sim.DT / 4.0)
			if s.bpos.x > 26.8: miss = Vector2(s.bpos.y - c.y, s.bpos.z - c.z).length(); break
		check("an aimed shot goes where it's aimed", miss < 0.15, "off by %.2f m" % miss)


func receiving() -> void:
	print("\n-- receiving")
	var got := 0
	for s in 40:
		var g := Sim.new(bal, s + 1)
		g.rpos = Vector2(0, (s % 9) - 4.0)
		g.feed(false)
		var i := SimInput.new()
		for k in 150:
			i.move = (g.ball2() - g.rpos).limit_length(1.0) * 0.5
			g.step(i)
			if g.has_ball: got += 1; break
	check("a rolling ball is picked up without a button", got >= 38, "%d of 40" % got)
	got = 0
	for s in 40:
		var g := Sim.new(bal, s + 1)
		g.rpos = Vector2(0, 0)
		g.feed(true)
		for k in 200:
			var i := SimInput.new()
			var l := g.landing()
			i.move = ((l - Vector2(0.4, 0)) - g.rpos).limit_length(1.0)
			i.kick = g.bpos.y > 0.6 and g.bpos.y < 2.1 and g.bvel.y < 0 and g.ball2().distance_to(g.rpos) < 1.2 and k % 8 == 0
			g.step(i)
			if g.has_ball: got += 1; break
	check("a high ball can be knocked down and controlled", got >= 34, "%d of 40" % got)


func rules() -> void:
	print("\n-- rules")
	var g := fresh()
	g.rpos = Vector2(10, 9); g.gpos = Vector2(26, 9)
	g.last_touch = "kick"; g.bpos = Vector3(26.5, 0.1, 0); g.bvel = Vector3(9, 0, 0)
	g.seen.clear()
	var ev := {}
	for k in 30:
		g.step(go(0))
		for e in g.events: ev[e.type] = true
	check("a kicked ball doesn't count", g.goals == 0 and ev.has("no_goal_kick"))
	g = fresh()
	g.rpos = Vector2(25.3, 0.9); g.lost_t = 2.0; g.gpos = Vector2(26, 9)
	run(g, go(1), 0.35)
	g.gpos = Vector2(26, 9)
	g.last_touch = "broom"; g.bpos = Vector3(24.5, 0.1, -0.8); g.bvel = Vector3(16, 0, 0)
	ev.clear()
	for k in 20:
		g.step(go(0))
		for e in g.events: ev[e.type] = true
	check("in the crease before the ball: no goal", g.goals == 0 and ev.has("no_goal_crease"), str(ev.keys()))
	for c: Array in [["carrying it in, body first, is fine", true, Sim.St.RUN, false, false], ["knocked in by somebody is fine", false, Sim.St.DOWN, false, false], ["diving in isn't", false, Sim.St.DOWN, true, true], ["walking in isn't", false, Sim.St.RUN, false, true]]:
		g = fresh(); var p := g.runners[0]
		p.pos = Vector2(25.7, 0.4); g.bpos = Vector3(24.6, 0.1, 1.2); p.was_in_crease = false; p.has_ball = c[1]; p.st = c[2]; p.dived = c[3]; p.step_crease(g)
		check("the crease: " + c[0], p.crease_early == c[4])
	g = fresh()
	g.rpos = Vector2(10, 9); g.gpos = Vector2(26, 9)
	g.last_touch = "broom"; g.bpos = Vector3(24.5, 0.1, 0); g.bvel = Vector3(16, 0, 0)
	run(g, go(0), 0.4)
	check("a clean shot counts", g.goals == 1)
	run(g, go(0), 3.0)
	check("a new ball arrives after a goal", g.dead_t <= 0.0 and g.bpos.x < 26.0)


## How often each shot beats the goalie from different places.
func goalie_odds() -> void:
	print("\n-- scoring chances against a set goalie, 200 shots each")
	var res := {}
	for c: Array in [["wrist", 21.0, 0.0], ["wrist", 21.0, 5.0], ["half", 17.0, 0.0], ["full", 17.0, 0.0], ["full", 9.0, 0.0], ["full", 0.0, 0.0], ["flip", 22.5, 0.0]]:
		var scored := 0
		for s in 200:
			var g := Sim.new(bal, s * 13 + 1)
			var aims: Array[Vector2] = [Vector2(1, 1), Vector2(1, -1), Vector2(-0.3, 1), Vector2(-0.3, -1)]
			var h := shoot(c[0], Vector2(c[1], c[2]), aims[s % 4], s * 13 + 1)
			for k in 170:
				h.step(go(0))
				if h.goals > 0: scored += 1; break
				if h.last_touch == "goalie" and h.bvel.x < 0.0: break
		res["%s%d%d" % [c[0], c[1], c[2]]] = scored
		print("      %-6s from %4.0f m out%s: %d%%" % [c[0], 27.0 - c[1], ", wide angle" if c[2] != 0.0 else "", scored / 2])
	check("a shot from centre almost never scores", res["full00"] <= 10)
	check("close shots are worth taking but not automatic", res["wrist210"] >= 24 and res["wrist210"] <= 130)


## Random button mashing: nothing may break or escape the rink, and the same inputs must give the same game.
func fuzz() -> void:
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shooters.json"))
	print("\n-- random play, 10 minutes of game time")
	var prints: Array[String] = []
	var bad := ""
	var t0 := Time.get_ticks_usec()
	for twice in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var g := Sim.new(bal, 42)
		var i := SimInput.new()
		var out_ticks := 0
		for k in 18000:
			if k % 20 == 0:
				i.move = Vector2(rng.randf_range(-0.7, 1), rng.randf_range(-1, 1))
				i.sprint = rng.randf() < 0.5
				i.shield = rng.randf() < 0.1
				i.windup = rng.randf() < 0.15
				i.side = [-1.0, 0.0, 1.0][rng.randi() % 3]
			i.aim = i.move
			i.wrist = rng.randf() < 0.01
			i.release_shot = i.windup and rng.randf() < 0.05
			i.pass_power = rng.randf() if rng.randf() < 0.01 else -1.0
			i.flip_power = rng.randf() if rng.randf() < 0.01 else -1.0
			i.kick = rng.randf() < 0.01
			i.dive = rng.randf() < 0.003
			i.knee = rng.randf() < 0.3 if k % 200 > 150 else false
			g.golf_style = k % 4000 > 2000
			g.shooter = people[["steady", "launcher", "puller", "grounder", "wild"][(k / 1000) % 5]]
			if k % 900 == 0:
				if k % 2700 != 0: g.rpos = Vector2(rng.randf_range(14, 24), rng.randf_range(-6, 6))   # spend most of it near the net
				g.feed(k % 1800 == 0)
			g.step(i)
			if not (g.bpos.is_finite() and g.rpos.is_finite() and g.bvel.is_finite()): bad = "bad number at tick %d" % k; break
			if Rink.edge(g.rpos) > 0.01: bad = "runner left the rink at tick %d" % k; break
			if Rink.edge(g.ball2()) > 0.2 and g.dead_t <= 0.0: out_ticks += 1
			else: out_ticks = 0
			if out_ticks > 60: bad = "ball stuck outside at tick %d, %s" % [k, g.bpos]; break
			if g.bvel.length() > 45.0: bad = "ball too fast at tick %d" % k; break
		prints.append(g.fingerprint())
		if twice == 0: print("      goals %d, shots on net %d" % [g.goals, g.shots])
	var us := (Time.get_ticks_usec() - t0) / 36000.0
	check("nothing breaks or leaves the rink", bad == "", bad)
	check("same inputs give exactly the same game", prints[0] == prints[1])
	check("fast enough to replay moments for online play", us < 500.0, "%.3f ms a step" % (us / 1000.0))


func seen(g: Sim, i: SimInput, secs: float) -> Dictionary:
	var out := {}
	for k in int(round(secs * 60.0)):
		g.step(i)
		for e in g.events: out[e.type] = true
	return out


func boards() -> void:
	print("\n-- pushing off the boards")
	var times: Array[float] = []
	for beside: bool in [true, false]:
		var g := fresh()
		g.rpos = Vector2(-10, 12.1 if beside else 5.0)
		var y := g.rpos.y; var k := 0
		while y - g.rpos.y < 3.0 and k < 200:
			g.step(go(0, -1, true)); k += 1
		times.append(k / 60.0)
	check("kicking off the boards beats a standing start", times[0] < times[1] * 0.8, "3 m in %.2f s, against %.2f s" % times)
	var g := fresh()
	g.rpos = Vector2(-20, 12.1)
	check("running along the boards doesn't set it off", not seen(g, go(1, 0, true), 3.0).has("push"))
	g = Sim.new(bal, 3); g.rpos = Vector2(-10, 12.1); g.bpos = Vector3(-10, 0.073, 11.4)
	run(g, go(0), 0.3); var ev := seen(g, go(0.2, -1, true), 1.0)
	check("you can do it with the ball", ev.has("push") and g.has_ball)


func big_swings() -> void:
	print("\n-- big swings, 300 each")
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shooters.json"))
	for id: String in people:
		if id.begins_with("_"): continue
		for golf: bool in [false, true]:
			var c := {"mishit_high": 0, "mishit_wide": 0, "mishit_low": 0}
			var hit := 0; var kmh := 0.0; var left := 0
			for s in 300:
				var g := Sim.new(bal, s * 17 + 3)
				g.shooter = people[id]; g.golf_style = golf
				g.rpos = Vector2(10, 0); g.bpos = Vector3(10.8, 0.073, 0.3)
				var i := go(0); i.windup = true
				run(g, i, 0.95)
				i = go(0); i.release_shot = true
				var ev := seen(g, i, 1.0 / 60.0)
				ev.merge(seen(g, go(0), 0.25))
				for m: String in c:
					if ev.has(m): c[m] += 1
				if ev.has("mishit_wide") and g.bvel.z < 0.0: left += 1
				if ev.has("strike"): hit += 1; kmh = maxf(kmh, g.last_shot_kmh)
			var bad: int = c.mishit_high + c.mishit_wide + c.mishit_low
			print("      %-9s %-5s up to %3.0f km/h, clean %2d%%  (high %d%%, wide %d%%, along the ice %d%%)" % [id, "golf" if golf else "drive", kmh, 100 - bad / 3, c.mishit_high / 3, c.mishit_wide / 3, c.mishit_low / 3])
			if hit < 300: check("every swing connects", false, "%s %d" % [id, hit])
			if id == "launcher": check("the launcher mostly launches it", c.mishit_high > c.mishit_wide and c.mishit_high > c.mishit_low)
			if id == "puller": check("the puller pulls it left", c.mishit_wide > c.mishit_high and left > c.mishit_wide * 0.9)
			if id == "grounder": check("the grounder keeps it on the ice", c.mishit_low > c.mishit_high * 3)
	var d := shoot("full", Vector2(0, 0), Vector2.ZERO, 5)
	run(d, go(0), 0.25)
	check("a golf swing is well above a drive", bal.golf_speed > bal.full_speed * 1.15, "%.0f against %.0f km/h" % [bal.golf_speed * 3.6, bal.full_speed * 3.6])
	var g2 := fresh(); g2.golf_style = true
	var w := go(0); w.windup = true
	run(g2, w, 0.9); w = go(0); w.release_shot = true; g2.step(w)
	run(g2, go(0), 0.4)
	check("a golf swing at nothing slows you down", g2.runners[0].recover_t > 0.2, "%.2f s" % g2.runners[0].recover_t)


func air_balls() -> void:
	print("\n-- hitting it out of the air")
	var hit := 0; var high := 0; var early := 0; var early_high := 0
	for s in 60:
		for wait: bool in [true, false]:
			var g := Sim.new(bal, s + 1)
			g.rpos = Vector2(0, 0); g.feed(true)
			var swung := false
			for k in 200:
				var l := g.landing()
				var i := SimInput.new()
				i.move = ((l - Vector2(0.5, 0)) - g.rpos).limit_length(1.0)
				var near := g.ball2().distance_to(g.rpos + g.runners[0].fwd() * 0.6) < 1.2 and g.bvel.y < 0.0
				if not swung and near and g.bpos.y < (1.6 if wait else 2.6) and g.bpos.y > 0.5:
					i.wrist = true; swung = true
				g.step(i)
				for e in g.events:
					if e.type == "air_hit":
						if wait: hit += 1
						else: early += 1
					if e.type == "high_broom":
						if wait: high += 1
						else: early_high += 1
	check("a well-timed swing hits it out of the air", hit >= 50, "%d of 60, high broom called %d times" % [hit, high])
	print("      swinging too early: hit %d of 60, high broom %d" % [early, early_high])
	var g := fresh(); g.rpos = Vector2(0, 0); g.bpos = Vector3(0.7, 1.7, 0); g.bvel = Vector3(0, 2.2, 0)
	var i := go(0); i.wrist = true
	var ev := {}
	g.step(i)
	ev = seen(g, go(0), 0.4)
	check("swinging above the shoulder is a high broom", ev.has("high_broom") and not ev.has("air_hit"), str(ev.keys()))


func jumps() -> void:
	print("\n-- jumping for a high ball")
	var got := 0; var flat := 0
	for s in 60:
		for hop: bool in [true, false]:
			var g := Sim.new(bal, s + 1)
			g.rpos = Vector2(0, 0)
			g.bpos = Vector3(4.0, 1.9 + (s % 5) * 0.03, 0.2); g.bvel = Vector3(-9.0, 3.2, 0)      # passes overhead at about 2.6 m
			for k in 60:
				var i := go(0)
				i.kick = hop and k == 12
				if not hop: g.runners[0].hop_t = 0.0; i.kick = false
				g.step(i)
				if g.last_touch == "hand":
					if hop: got += 1
					else: flat += 1
					break
	check("E jumps and knocks down a ball that's over your head", got >= 50 and flat == 0, "%d of 60" % got)


func dives() -> void:
	print("\n-- diving for the ball")
	var got := 0; var up := 0; var stood := 0
	for s in 60:
		var g := Sim.new(bal, s + 1)
		g.rpos = Vector2(0, 0)
		var a := (s % 11 - 5) * 0.12
		var d := 2.2 + (s % 5) * 0.25
		run(g, go(1, 0, true), 0.6)
		var b := g.rpos + Vector2(cos(a), sin(a)) * d
		g.bpos = Vector3(b.x, 0.073, b.y); g.bvel = Vector3(3, 0, (s % 3 - 1) * 2.0); g.has_ball = false
		if g.runners[0].in_reach(g): stood += 1
		var i := go(1); i.dive = true
		var ev := seen(g, i, 1.0 / 60.0)
		ev.merge(seen(g, go(0), 1.6))
		if ev.has("dive_got"): got += 1
		if g.has_ball and g.st == Sim.St.RUN: up += 1
	check("a dive gets balls you can't reach standing", got >= 50 and stood == 0, "%d of 60" % got)
	check("you get up with the ball", up >= got - 4, "%d of %d" % [up, got])
	var g := fresh(); g.rpos = Vector2(0, 0); g.bpos = Vector3(2.2, 0.073, 0)
	var i := go(1); i.dive = true
	g.step(i); run(g, go(0), 0.5)
	var held := g.dive_hold
	i = go(0); i.pass_power = 0.5; i.aim = Vector2(0, 1); g.step(i)
	check("you can sweep it away while lying down", held and g.bvel.z > 7.0, "%.1f m/s" % g.bvel.z)


func knees() -> void:
	print("\n-- the hand-pass trick shot")
	for sd: float in [1.0, -1.0]:
		var g := Sim.new(bal, 4)
		g.rpos = Vector2(10, 0); g.bpos = Vector3(10.8, 0.073, 0.3 * sd); g.side = 0.6 * sd
		run(g, go(1), 0.7)
		var i := go(0); i.knee = true
		g.runners[0].hand = sd                 # the free hand is on the other side from the broom
		var wide := 0.0; var out := 0.0
		for k in 42:
			g.step(i)
			var across := (g.ball2() - g.rpos).dot(g.runners[0].right()) * sd
			wide = maxf(wide, across); out = minf(out, across)
		var on := g.st == Sim.St.KNEES
		i.knee = false
		g.step(i)
		check("ball goes from the free hand right across to the broom on the %s, then gets swept" % ["right" if sd > 0 else "left"], on and out < -0.55 and wide > 1.5 and g.bvel.length() > 14.0 and g.last_touch == "broom", "from %.2f to %.2f m, %.0f km/h" % [out, wide, g.bvel.length() * 3.6])
		run(g, go(0), 0.6)
		check("and you get back up", g.st == Sim.St.RUN)
	# does it beat the goalie by going round? compare with a plain wrist shot from the same run
	var res := [0, 0]
	for s in 150:
		for trick in 2:
			var g := Sim.new(bal, s * 13 + 1)
			g.rpos = Vector2(16.5, 0); g.bpos = Vector3(17.3, 0.073, 0.3)
			run(g, go(1), 1.0)
			var i := go(0.0); i.aim = Vector2(0.0, 0.8 if s % 2 == 0 else -0.8)
			if trick == 1:
				i.knee = true; run(g, i, 0.62); i.knee = false
			else:
				i.wrist = true; g.step(i); i.wrist = false
			for k in 120:
				g.step(i)
				if g.goals > 0: res[trick] += 1; break
	print("      from about 6 m on the run: wrist shot scores %d%%, trick shot %d%%" % [res[0] * 100 / 150, res[1] * 100 / 150])
	check("it's worth using, but no sure thing", res[1] >= 30 and res[1] <= 120)


## The goalie moves: knees for low ones, dives for wide ones, falls on loose balls, and gets back up.
func goalie_moves() -> void:
	print("\n-- the goalie")
	var knees_n := 0; var dives_n := 0; var up_again := 0
	for s in 60:
		var h := shoot("wrist", Vector2(21, 0) if s % 2 == 0 else Vector2(22.5, 4), Vector2(-0.3, 1 if s % 4 < 2 else -1), s * 13 + 1)
		var most := 0
		for k in 60:
			h.step(go(0)); most = maxi(most, h.goalies[0].st if h.goalies[0].st < 3 else 0)
		knees_n += int(most == Goalie.DOWN); dives_n += int(most == Goalie.DIVE)
		run(h, go(-1), 3.0)
		up_again += int(h.goalies[0].st == Goalie.UP)
	check("low shots bring the goalie down, wide ones make them dive", knees_n >= 15 and dives_n >= 3, "%d knees, %d dives of 60" % [knees_n, dives_n])
	check("and they get back up", up_again == 60, "%d of 60" % up_again)
	var g := fresh(); g.rpos = Vector2(0, 5); g.bpos = Vector3(24.6, 0.073, 1.2)
	var ev := {}; var covered := false
	for k in 120:
		g.step(go(0)); covered = covered or g.goalies[0].st == Goalie.COVER
		for e in g.events: ev[e.type] = true
	check("a loose ball near the net gets smothered", ev.has("smother") and covered)
	run(g, go(0), 2.0)
	check("then thrown out to someone", g.goalies[0].hold <= 0.0 and g.goalies[0].st == Goalie.UP and g.bpos.x < 25.0, "ball at %.1f" % g.bpos.x)


## Throws a ball at something and says which way it went after: + is on through, - is bounced back.
func throw_at(g: Sim, from: Vector3, v: Vector3, secs := 0.5) -> Vector3:
	g.bpos = from; g.bvel = v; g.free_ball(null); g.last_by = -1; g.shot_live = false
	for p: Runner in g.runners: p.lost_t = 0.0
	g.m = null
	for k in int(secs * 60):
		for s in Sim.SUB: g._close = g.runners; g._step_ball(Sim.DT / Sim.SUB)
	return g.bpos


## The ball is a solid thing: it comes off legs, bodies, heads, goalies from any side, posts, bar and netting.
func solid() -> void:
	print("\n-- what the ball bounces off")
	for c: Array in [["a leg", 0.17, 0.2, false], ["the other leg", -0.17, 0.2, false], ["the body", 0.0, 1.1, false], ["the head", 0.0, 1.66, false],
			["nothing between the feet", 0.0, 0.073, true], ["nothing over the head", 0.0, 2.1, true], ["nothing beside them", 0.4, 0.5, true]]:
		var g := fresh(); g.rpos = Vector2(0, 0); g.runners[0].face = PI
		var b := throw_at(g, Vector3(-1.0, c[2], c[1]), Vector3(14, 0.3, 0), 0.15)
		check("into a player: %s" % c[0], (b.x > 0.4) == c[3], "ended at %.2f" % b.x)
	var g := fresh(); g.rpos = Vector2(0, 0); g.runners[0].face = 0.0; g.runners[0].st = Sim.St.DOWN
	check("into someone lying on the ice", throw_at(g, Vector3(0.4, 0.073, -1.2), Vector3(0, 0, 12), 0.2).z < 0.0)
	g = fresh(); g.rpos = Vector2(0, 0); g.runners[0].st = Sim.St.DOWN; g.runners[0].face = 0.0
	check("over someone lying on the ice", throw_at(g, Vector3(0.4, 0.8, -1.2), Vector3(0, 0, 12), 0.15).z > 0.3)
	for st: int in [Goalie.UP, Goalie.DOWN, Goalie.DIVE]:
		g = fresh(); g.rpos = Vector2(-20, 0); g.goalies[0].pos = Vector2(24.2, 0); g.goalies[0].st = st; g.goalies[0].way = 1.0
		check("off the goalie's back, %s" % ["standing", "on the knees", "lying"][st], throw_at(g, Vector3(25.2, 0.2, 0.2), Vector3(-10, 0, 0), 0.15).x > 24.2)
	var x := Rink.GOAL_X; var w := Rink.GOAL_HALF + Rink.POST_R; var top := Rink.GOAL_H + Rink.POST_R
	for c: Array in [["post from the front", Vector3(x - 1, 0.5, w), Vector3(20, 0, 0), func(b: Vector3) -> bool: return b.x < x],
			["other post from the front", Vector3(x - 1, 0.5, -w), Vector3(20, 0, 0), func(b: Vector3) -> bool: return b.x < x],
			["crossbar from the front", Vector3(x - 1, top, 0.3), Vector3(20, 0.3, 0), func(b: Vector3) -> bool: return b.x < x],
			["side of the net", Vector3(x + 0.4, 0.3, w + 1.0), Vector3(0, 0, -15), func(b: Vector3) -> bool: return b.z > w],
			["back of the net", Vector3(x + Rink.GOAL_DEPTH + 0.8, 0.3, 0), Vector3(-15, 0, 0), func(b: Vector3) -> bool: return b.x > x + Rink.GOAL_DEPTH],
			["top of the net", Vector3(x + 0.4, top + 0.5, 0.2), Vector3(0, -8, 0), func(b: Vector3) -> bool: return b.y > top]]:
		g = fresh(); g.rpos = Vector2(-20, 0); g.gpos = Vector2(20, 9)
		check("off the " + c[0], c[3].call(throw_at(g, c[1], c[2], 0.12)), "%s" % g.bpos)


## Only a ball that comes in by the front counts: not one that lands on the back or the side of the netting, at any height.
func behind_net() -> void:
	print("\n-- from behind the net")
	var wrong := 0; var tries := 0
	for y in 15:
		for how in 6:
			var g := fresh(); g.rpos = Vector2(-20, 0); g.gpos = Vector2(20, 9); tries += 1
			var from := Vector3(Rink.GOAL_X + 2.0, 0.1 + y * 0.1, -0.8 + how * 0.3)
			var v := [Vector3(-4, 1, 0), Vector3(-9, 4, 0), Vector3(-15, 0, 0)][how % 3] as Vector3
			throw_at(g, from, v, 0.4); wrong += g.goals
	check("a ball against the back of the net is no goal", wrong == 0, "%d of %d counted" % [wrong, tries])
	# a defender beside their own net: a shot that's too hard to stop glances off wide, and they don't drag it in themselves
	var in_own := 0; var touched := 0
	for k in 120:
		var g := fresh(); g.rng_state = k * 7919 + 1; g.goalies.clear(); var p: Runner = g.runners[0]
		p.pos = Vector2(-20.0 - k % 5, (k % 7 - 3) * 0.3); p.face = 0.0; p.side = 0.75
		g.bpos = Vector3(-14, 0.1, p.pos.y + 0.45); g.last_team = 1; g.last_by = -1; g.bvel = Vector3(-26.0, 0, 0)
		for j in 150:
			g.step(go(0))
			if g.last_by == 0: p.pos = Vector2(10, 9); p.has_ball = false; g.carrier = -1      # out of it: where does the ball go now?
			if g.dead_t > 0.0: in_own += int(g.last_by == 0 and g.last_touch == "broom"); break
		touched += int(g.last_touch == "broom")
	check("a shot too hard to stop glances off the broom, but not into their own net", in_own == 0 and touched > 60, "%d in, %d touched" % [in_own, touched])
	# chasing back toward their own net and pressing shoot, which is also the button for a hit: never a shot at their own goalie
	for how: String in ["a loose ball", "somebody else's ball", "their own ball"]:
		var at_net := 0; var got := 0; var n := 0
		for k in 160:
			var g := fresh(); g.rng_state = k * 104729 + 1; var p: Runner = g.runners[0]; n += 1
			p.pos = Vector2(-2.0 - k % 20, (k % 9 - 4) * 0.8); var net := Vector2(-Rink.GOAL_X, 0); var way := (net - p.pos).normalized()
			p.face = way.angle(); p.vel = way * 4.0; g.goalies.clear()
			g.bpos = Vector3(p.pos.x + way.x * 1.6, 0.08, p.pos.y + way.y * 1.6); g.bvel = Vector3(way.x * 3.0, 0, way.y * 3.0); g.last_team = 1; g.last_by = -1
			if how == "somebody else's ball":
				var q := Runner.new(); q.idx = 1; q.team = 1; q.att = -1.0; q.pos = p.pos + way * 1.7 + way.orthogonal() * 0.9; q.face = way.angle(); q.vel = way * 3.5; g.runners.append(q); g.carrier = 1; q.has_ball = true
			elif how == "their own ball": g.bpos = Vector3(p.pos.x + way.x * 0.8, 0.08, p.pos.y + way.y * 0.8); p.has_ball = true; g.carrier = 0
			var mouse := k % 2 == 0; var shot := false; var mine := false
			for j in 50:
				var i := go(0); i.move = way; i.aim = way; i.has_point = mouse; i.point = Vector3(net.x, 0.1, net.y) if k % 4 == 0 else g.bpos + Vector3(way.x, 0, way.y)
				i.wrist = j % 12 == 4 and k % 3 > 0; i.windup = k % 3 == 0 and j < 14; i.release_shot = k % 3 == 0 and j == 14
				g.step([i] if g.runners.size() > 1 else i)
				var gap := g.bpos.x + Rink.GOAL_X
				mine = mine or g.last_by == 0
				shot = shot or g.last_by == 0 and g.bvel.x < -9.0 and gap > 0.5 and absf(g.bpos.z + g.bvel.z / absf(g.bvel.x) * gap) < Rink.GOAL_HALF + 0.3
			at_net += int(shot); got += int(mine)
		check("shoot pressed facing their own net, %s: never at it" % how, at_net == 0 and got > n * 0.6, "%d at it, played it %d times of %d" % [at_net, got, n])


## Hits near the boards, and which way people go down.
func boards_hits() -> void:
	print("\n-- into the boards")
	var lost := 0
	for k in 80:                           # coming down just behind the glass
		var o := fresh(); o.bpos = Vector3(29.2, 3.6 + k * 0.01, 0); o.bvel = Vector3(10.5, -4.0, 0); var called := false
		for j in 60:
			o.step(go(0)); called = called or o.dead_t > 0.0
		lost += int(not called and Rink.edge(o.ball2()) > 0.1)
	check("a ball that drops in right behind the glass is out", lost == 0, "%d of 80 lost" % lost)
	var fell := {}; var bang := {}; var order := 0
	for near: bool in [true, false]:
		for s in 60:
			var g := fresh(); g.rng_state = s * 7919 + 1
			var y := 12.6 if near else 0.0
			g.rpos = Vector2(0, y - 0.8); g.rvel = Vector2(0, 4.6); g.runners[0].hit_dir = Vector2(0, 1); g.runners[0].hit_t = 0.2
			var q := Runner.new(); q.idx = 1; q.team = 1; q.att = -1.0; q.pos = Vector2(0, y); q.face = 0.0; g.runners.append(q)
			g.events.clear(); g._hit(g.runners[0], q)
			var down := false; var banged := false; var up_first := true
			for k in 45:
				for e in g.events: if e.type == "boards_hit": banged = true
				if q.st == Sim.St.DOWN and not down: down = true; up_first = banged
				g.events.clear(); q.step_body(g, go(0))
			fell[near] = fell.get(near, 0) + int(down); bang[near] = bang.get(near, 0) + int(banged)
			if near and down: order += int(up_first)
	check("the same hit floors more people against the boards", fell[true] > fell[false] + 10, "%d against the boards, %d in the open, of 60" % [fell[true], fell[false]])
	check("and only those shake them", bang.get(true, 0) >= 55 and bang.get(false, 0) == 0, "%s" % bang)
	check("they hit the boards first and go down after that", order == fell[true], "%d of %d" % [order, fell[true]])
	var g := fresh(); g.rpos = Vector2(0, 11.8); g.runners[0].knock(g, false, Vector2(0, 5), 0.6)
	for k in 30: g.runners[0].step_body(g, go(0))
	check("shoved off balance into them: down you go", g.runners[0].st == Sim.St.DOWN)
	var ways := {}
	for c: Array in [["forward", 0.0], ["back", PI], ["side", PI * 0.5]]:
		g = fresh(); g.rpos = Vector2(0, 0); g.face = 0.0
		g.runners[0].knock(g, true, Vector2.from_angle(c[1]) * 3.0, 1.0); ways[c[0]] = absf(wrapf(g.runners[0].fall_a - c[1], -PI, PI)) < 0.1
	check("people go down the way they were knocked", ways.forward and ways.back and ways.side)
	var worst := -9.0
	for k in 40:
		g = fresh(); g.rpos = Vector2(20 + k * 0.17, 12.4 - k * 0.1); g.runners[0].knock(g, true, Vector2(3, 3), 1.0)
		for n in 50: g.runners[0].step_body(g, go(0))
		worst = maxf(worst, Rink.edge(g.rpos + Vector2.from_angle(g.runners[0].fall_a) * 1.7))
	check("nobody ends up lying through the boards", worst < 0.02, "closest %.2f m inside" % -worst)


## Left and right, big and small.
func people() -> void:
	print("\n-- hands and sizes")
	var speed := {}
	for side: float in [1.0, -1.0]:
		for hand: float in [1.0, -1.0]:
			var g := Sim.new(bal, 4)
			g.runners[0].hand = hand; g.side = 0.6 * side
			g.rpos = Vector2(5, 0); g.bpos = Vector3(5.8, 0.073, 0.4 * side)
			var i := go(0); i.side = side; run(g, i, 0.8)
			i.wrist = true; g.step(i); i.wrist = false; run(g, i, 0.12)
			speed[[side, hand]] = g.bvel.length()
	check("the backhand is weaker, for lefties and righties alike", speed[[1.0, 1.0]] > speed[[-1.0, 1.0]] * 1.05 and speed[[-1.0, -1.0]] > speed[[1.0, -1.0]] * 1.05 and absf(speed[[1.0, 1.0]] - speed[[-1.0, -1.0]]) < 1.0,
		"%.0f and %.0f km/h" % [speed[[1.0, 1.0]] * 3.6, speed[[-1.0, 1.0]] * 3.6])
	var small := Teams.clean_player({"name": "Small", "height": 160, "weight": 57, "shoots": "L"}); var big := Teams.clean_player({"name": "Big", "height": 196, "weight": 110, "shoots": "R", "gear": small.gear})
	check("big ones hit harder and stay up, small ones get going quicker", big.does.hit > small.does.hit * 1.15 and big.does.solid > small.does.solid * 1.15 and small.does.accel > big.does.accel * 1.08 and big.does.reach > small.does.reach, "%s %s" % [small.does, big.does])
	check("sizes stay sensible", Teams.clean_player({"height": 900, "weight": -4, "shoots": "X"}).height <= 205 and Teams.clean_player({"weight": -4}).weight >= 48)


func scoops() -> void:
	print("\n-- scooping")
	for p: Array in [["tap", 0.0], ["half", 0.5], ["full", 1.0]]:
		var g := shoot("flip", Vector2(-20, 0), Vector2.ZERO, 6, p[1])
		var top := 0.0; var over := 9.0; var land := 0.0; var x0 := -19.2
		for k in 300:
			g.step(go(0))
			top = maxf(top, g.bpos.y)
			if g.bpos.x > x0 + 2.0 and over == 9.0: over = g.bpos.y
			if land == 0.0 and top > 0.8 and g.bpos.y < 0.1: land = g.bpos.x - x0
		check("%s scoop clears a player 2 m away" % p[0], over > 1.7 or (p[1] > 0.0 and over > 1.0), "%.1f m high there, peak %.1f m, lands %.0f m away" % [over, top, land])


## Held far too long, a flip hits the roof and the whistle goes. A normal one never does, from anywhere.
func roof() -> void:
	print("\n-- the roof")
	for d: Array in [[0.0, false], [0.5, false], [1.0, false], [1.25, true]]:
		var hits := 0
		var calls := 0
		var top := 0.0
		for k in 20:
			var had := calls
			var g := shoot("flip", Vector2(-24.0 + k * 2.0, -10.0 + (k % 5) * 5.0), Vector2(1, 0.2), k + 1, d[0])
			for w in 60 * 3:
				g.step(go(0))
				top = maxf(top, g.bpos.y)
				for e: Dictionary in g.events:
					hits += int(e.type == "beam")
					calls += int(e.type == "roof")
				if calls > had: break
		check("a flip at %.2f %s" % [d[0], "hits the roof and is whistled" if d[1] else "stays under it"], hits >= 18 and calls >= 18 if d[1] else hits + calls == 0, "%d hits, %d whistles, highest %.1f m" % [hits, calls, top])
