extends SceneTree
## Who a pass goes to, and who fills in for whom. godot --headless --path . -s tests/mates_rules.gd
var bad := 0
var w: Sim
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func fresh() -> Runner:
	var teams := Teams.load_all(); var r := Match.load_rules(); r.injuries = false
	w = Match.create(Sim.load_balance(), r, teams[0], teams[1], 5); w.human_team = [0]; w.ctrl0 = 0; w.m.phase = Match.Ph.PLAY
	for q: Runner in w.runners: q.pos = Vector2(-26.0 + q.idx * 0.3, 12.0); q.vel = Vector2.ZERO; q.out = q.job == 5
	var p := w.runners[0]; p.pos = Vector2(0, 0); p.face = 0.0; p.has_ball = true; w.carrier = 0; w.bpos = Vector3(0.6, 0.07, 0); w.bvel = Vector3.ZERO
	return p
func _init() -> void:
	var p := fresh(); var a := p.att
	p.pos.x = 3.0 * a; w.bpos.x = 3.6 * a
	var q := w.runners[1]; var o := w.runners[2]; var foe := w.runners[5]
	q.pos = Vector2(12.0 * a, 0.5); o.pos = Vector2(11.0 * a, 6.0)
	check("straight at somebody: them", p.mate_for(w, Vector2(a, 0.05)) == 1)
	foe.pos = Vector2(8.0 * a, 0.3)
	check("still them with an opponent in the way", p.mate_for(w, Vector2(a, 0.05)) == 1)
	check("in between the two: the open one", p.mate_for(w, Vector2(a, 0).rotated(0.28 * a)) == 2)
	check("50 degrees off and nobody else: still finds them", p.mate_for(w, Vector2(a, 0).rotated(-0.85 * a)) == 1)
	check("the mouse right by one of them decides", p.mate_for(w, Vector2(8.0 * a, 3.4), Vector2(11.0 * a, 5.0)) == 2)
	check("nobody well off to the side by surprise", p.mate_for(w, Vector2(0, -1)) == -1)
	p.swing_target = Vector3(20.0 * a, 0, 5.5); o.vel = Vector2(5.0 * a, 0); p._find_mate(w)
	check("a running one gets it ahead of them", p.sent_to == 2 and (p.swing_target.x - o.pos.x) * a > 1.2, "%.1f m ahead" % ((p.swing_target.x - o.pos.x) * a))
	# filling in: you're a forward standing back on their blue line, the ball in deep
	for spot: Array in [[Vector2(10.5, 5.0), true], [Vector2(18.0, 0.0), false]]:
		p = fresh(); a = p.att
		var sk := Brain.load_skills(); var br := Brain.new(sk.medium, sk.medium, 3)
		for j in 5: w.runners[j].pos = [spot[0] * a, Vector2(17.0, -6.0) * a, Vector2(17.0, 6.0) * a, Vector2(10.5, -5.0) * a, Vector2(10.0, 4.0) * a][j]
		for j in 5: w.runners[5 + j].pos = Vector2(22.0 * a, -4.0 + j * 2.0)
		w.bpos = Vector3(p.pos.x + 0.6 * a, 0.07, p.pos.y)
		var least := 99.0; var close := ""; var back := 99.0; var deep := -99.0
		for k in 240:
			w.tick += 1; w.carrier = 0; p.has_ball = true
			var ins := br.think(w)
			for j in range(1, 5):                              # move them by hand: only the choice of where to go is tested
				var r := w.runners[j]; r.vel = ins[j].move * 5.5; r.pos += r.vel * Sim.DT
			if k > 90:
				for j in range(1, 5):
					if w.runners[j].pos.distance_to(p.pos) < least: least = w.runners[j].pos.distance_to(p.pos); close = "job %d as %d at step %d, going to %s, net %d help %d" % [j, br._as[j], k, br.plans[j].to, br._net[0], br._helper(w, 0)]
					back = minf(back, w.runners[j].pos.x * a)
				deep = maxf(deep, w.runners[4].pos.x * a)
		if spot[1]:
			check("you on the defender's spot: that defender goes up", br._as[4] < 3 and deep > 13.0, "to %.1f m, job %d" % [deep, br._as[4]])
			check("nobody goes back over the red line", back > 0.0, "furthest back %.1f" % back)
		else: check("you in your own place: the defence stays home", br._as[4] == 4 and br._as[3] == 3)
		check("nobody stands within reach of you", least > 2.0, "%.1f m, %s" % [least, close])
	print("MATES RULES: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
