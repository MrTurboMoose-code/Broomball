extends SceneTree
## A pass to your own goalie: they get it, it's never a goal, and with the other team near they cover it for a whistle (playtest, R46). tests/h.sh to_goalie.gd
var bad := 0
func check(what: String, ok: bool, more := "") -> void: print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _initialize() -> void:
	var sk := Brain.load_skills(); var all := Teams.load_all(); var got := {"near": [0, 0, 0, 0], "far": [0, 0, 0, 0]}; var others := 0; var meant := 0
	for n in 100:
		var near := n % 2 == 0; var rng := RandomNumberGenerator.new(); rng.seed = n + 1
		var w := Match.create(Sim.load_balance(), Match.load_rules(), all[n % 8], all[(n + 3) % 8], n + 5)
		w.human_team.assign([0]); w.ctrl0 = 0; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 9.0; w.dead_t = 0.0
		var me := w.runners[0]; var s := -me.att; var g := w.goalies[0]
		me.pos = Vector2(s * rng.randf_range(8.0, 22.0), rng.randf_range(-7.0, 7.0)); me.vel = Vector2.ZERO; var k := 0
		for p: Runner in w.runners:
			if p == me or p.out: continue
			k += 1; p.pos = Vector2(-s * (3.0 + k), 10.0 - k * 1.6) if p.team == 0 or not near or k % 5 != 2 else me.pos + Vector2(-s * 1.8, 0.8)      # with "near" one of theirs is right behind
		var to := (g.pos - me.pos).normalized(); me.face = to.angle(); w.bpos = Vector3(me.pos.x + to.x * 0.7, 0.073, me.pos.y + to.y * 0.7); w.bvel = Vector3.ZERO; w.carrier = 0; me.has_ball = true; w.last_team = 0; w.last_by = 0; w.m._zone = s
		var brain := Brain.new(sk.medium, sk.medium, n); var end := ""
		for t in 240:
			var i := SimInput.new(); i.aim = (w.goalies[0].pos - w.ball2()).normalized().rotated(rng.randf_range(-0.2, 0.2))
			if t == 25:
				i.pass_power = 0.3
			w.step([i], brain.think(w))
			if t == 25 and me.sent_to == Runner.KEEPER: meant += 1
			if w.m.phase == Match.Ph.STOP: end = w.m.why; break
			if t > 25 and w.goalies[0].hold > 0.0: end = "held"
		var row: Array = got["near" if near else "far"]
		if end == "goal": row[3] += 1
		elif end == "frozen": row[0] += 1
		elif end == "held": row[1] += 1
		else: row[2] += 1
	check("aimed at the goalie it's for the goalie", meant >= 94, "%d of 100" % meant)
	check("never in their own net", got.near[3] + got.far[3] == 0, str(got))
	check("they nearly always get it", got.near[2] + got.far[2] <= 10, "%d didn't" % (got.near[2] + got.far[2]))
	check("with somebody of theirs near: covered, whistle", got.near[0] >= got.near[1], "whistle, kept, something else, goal: %s" % [got.near])
	# a teammate that way is still who it's for
	var w := Match.create(Sim.load_balance(), Match.load_rules(), all[0], all[1], 3); w.human_team.assign([0]); w.ctrl0 = 0; var me := w.runners[0]; me.pos = Vector2(-me.att * 12.0, 0.0); me.has_ball = false
	for p: Runner in w.runners: if p != me: p.pos = Vector2(me.att * 10.0, 3.0 + p.idx * 0.5)
	w.runners[1].pos = Vector2(-me.att * 18.0, 0.2); check("a teammate in between gets it instead", not me.back_to_goalie(w, Vector2(-me.att, 0.03)))
	w.runners[1].pos = Vector2(me.att * 4.0, 8.0); check("and without one it's the goalie", me.back_to_goalie(w, Vector2(-me.att, 0.03)))
	print("TO GOALIE: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
