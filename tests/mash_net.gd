extends SceneTree
## Somebody parked in front of the net who keeps hitting Shoot at whatever comes back (playtest, R30). How often does it go in?
## godot --headless --path . -s tests/mash_net.gd -- [n=300] [skill=medium] [alone] [every=9] [how=mash|one] [say]
## alone = only the masher and the goalie, otherwise a real game around them. every = ticks between presses. one = a single shot, no second try.

static func press(p: Runner, w: Sim, k: int, every: int, spot: Vector2, home: Vector2, o: Dictionary) -> SimInput:
	var i := SimInput.new()
	var b := w.ball2() + w.ballv2() * 0.12
	var to := b - Vector2(p.att * 0.5, 0) - p.pos            # stays on the ice side of it, facing the net
	if o.move == "stand": to = home - p.pos
	elif o.move == "in": to = Vector2(p.att * (Rink.GOAL_X - 1.9), clampf(b.y, -1.0, 1.0)) - p.pos      # in to the edge of the crease and along with the ball
	i.move = to.limit_length(1.0) if to.length() > 0.25 else Vector2.ZERO
	if o.aim == "stick":                                      # toward the net, left or right of it: always a high one
		i.aim = Vector2(p.att, spot.x).normalized()
	else:
		i.has_point = true
		i.point = Vector3(Rink.GOAL_X * p.att, spot.y, spot.x)
		i.aim = Vector2(p.att, signf(spot.x))
	i.wrist = k % every == 0
	return i


## One go: the ball on their broom 2 to 5 m out. Ends with a goal, a whistle, or the ball away from the net.
static func go(bal: Dictionary, skill: String, sd: int, every: int, how: String, alone: bool, o: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var sk := Brain.load_skills(); var teams := Teams.load_all(); var rules := Match.load_rules(); rules.hit_others = false
	var w := Match.create(bal, rules, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919)
	w.human_team.assign([0]); w.m._setup_draw(w, Vector2.ZERO)
	w.m.ease = [1.0, float(sk[skill].goalie)]
	if "close" in w.m: w.m.close = [{}, sk[skill].get("goalie_close", {})]
	var br := Brain.new(sk.hard if skill == "hard" else sk.mates, sk[skill], sd)
	while not w.m.live() or not w.m.drawn: w.step([SimInput.new()], br.think(w))
	var p: Runner = w.runners[0]; var a := p.att; var g: Goalie = w.goalies[0] if w.goalies[0].team != p.team else w.goalies[1]
	w.set_ctrl(0, 0); w.free_ball(null); g.reset()
	for q: Runner in w.runners:
		if q.out: continue
		q.vel = Vector2.ZERO
		if q != p: q.pos = Vector2(a * rng.randf_range(12, 21), rng.randf_range(-7, 7)) if not alone else Vector2(-a * 20.0, q.idx - 5.0)
	p.pos = Vector2(a * (Rink.GOAL_X - rng.randf_range(float(o.near), float(o.far))), rng.randf_range(-1.6, 1.6)); p.face = (Vector2(a * Rink.GOAL_X, 0) - p.pos).angle()
	w.bpos = Vector3(p.pos.x + a * 0.8, 0.073, p.pos.y + 0.2); w.bvel = Vector3.ZERO
	var out := {"end": "time", "tries": 0, "air": 0, "t": 0.0}
	var spot := Vector2.ZERO; var shot := false; var home := p.pos
	for k in 30:                                               # half a second with the ball there first, so the goalie is set
		w.set_ctrl(0, 0)
		var still: Array = []
		for q: Runner in w.runners: still.append(SimInput.new()); q.vel = Vector2.ZERO
		w.bpos = Vector3(p.pos.x + a * 0.8, 0.073, p.pos.y + 0.2); w.bvel = Vector3.ZERO
		w.step([SimInput.new()], still)
	for f: Goalie in w.goalies: f.hold = 0.0; f.smother = 0.0
	for k in 60 * 8:
		w.set_ctrl(0, 0)
		if k % 20 == 0: spot = Vector2(rng.randf_range(-0.85, 0.85), rng.randf_range(float(o.low), float(o.high)))
		var i := press(p, w, k, every, spot, home, o)
		if k < 6 or how == "one" and shot: i.wrist = false
		var ai := br.think(w)
		if alone:
			for q in ai.size(): ai[q] = SimInput.new()
		w.step([i], ai)
		for e: Dictionary in w.events:
			if o.say != "" and not e.type in ["tap", "squeak", "shot_speed", "bounce"]:
				print("   %d %.2f %s who %d  ball %.1f out, %.1f across, %.1f up, going %.1v   him %.1f out %.1f   goalie st %d at %.1f out %.1f" % [sd, k / 60.0, e.type, e.get("who", -1), Rink.GOAL_X - w.bpos.x * a, w.bpos.z, w.bpos.y, w.bvel, Rink.GOAL_X - p.pos.x * a, p.pos.y, g.st, Rink.GOAL_X - g.pos.x * a, g.pos.y])
			if e.type == "strike" and e.who == p.idx: out.tries += 1; shot = true
			if e.type == "air_hit" and e.who == p.idx: out.air += 1
			if e.type == "goal": out.end = "goal"
			if e.type in ["frozen", "whistle"] and out.end == "time": out.end = "frozen"
		out.t = k / 60.0
		if out.end != "time": break
		if not w.m.live(): out.end = "stopped"; break
		if g.hold > 0.0: out.end = "held"; break
		if w.ball2().distance_to(Vector2(a * Rink.GOAL_X, 0)) > 9.0 or w.carrier >= 0 and w.runners[w.carrier].team != p.team and w.runners[w.carrier].pos.distance_to(p.pos) > 2.5: out.end = "cleared"; break
		if how == "one" and shot and w.last_touch == "goalie": out.end = "saved"; break
	return out


func _init() -> void:
	var o := {"n": "300", "skill": "easy,medium,hard", "every": "9", "how": "mash", "near": "2.2", "far": "5.0", "low": "0.1", "high": "1.2", "move": "chase", "aim": "mouse", "say": ""}
	var args := OS.get_cmdline_user_args(); var bal := Sim.load_balance()
	for x in args:
		if "=" in x: o[x.get_slice("=", 0)] = x.get_slice("=", 1)
	for key: String in o:                                      # any number out of balance.json can be tried too
		if bal.has(key): bal[key] = float(o[key])
	for skill: String in (o.skill as String).split(","):
		var ends := {}; var tries := 0; var air := 0; var t := 0.0; var by_try := [0, 0, 0, 0, 0]
		for s in int(o.n):
			var r := go(bal, skill, s + 1, int(o.every), o.how, "alone" in args, o)
			ends[r.end] = ends.get(r.end, 0) + 1; tries += r.tries; air += r.air; t += r.t
			if r.end == "goal": by_try[clampi(r.tries - 1, 0, 4)] += 1
		print("%s %-6s goal %.0f%%   tries %.1f (%.1f in the air)  %.1f s   goals on try 1,2,3,4,5+: %s   %s" % [o.how, skill, ends.get("goal", 0) * 100.0 / int(o.n), tries / float(o.n), air / float(o.n), t / float(o.n), by_try, ends])
	quit()
