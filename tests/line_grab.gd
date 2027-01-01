extends SceneTree
## A goalie grabbing the ball at the goal line: over it completely = goal, not completely = no goal (playtest, R48). tests/h.sh line_grab.gd
func _init() -> void:
	var bal := Sim.load_balance(); var bad := 0; var goals := 0; var held := 0; var far_in := -9.0; var near_goal := 9.0; var r: float = bal.ball_radius
	for s in 400:                                       # rolling in slowly right beside him, and he gets hold of it a bit sooner or later every time
		var g := Sim.new(bal, s + 1); var k: Goalie = g.goalies[0]; g.runners[0].pos = Vector2(0, 8); k.pos = Vector2(26.62 * k.side, 0.0)
		g.bpos = Vector3((26.6 + s % 7 * 0.05) * k.side, r, 0.62 if s % 2 else -0.62); g.bvel = Vector3((0.6 + s % 5 * 0.5) * k.side, 0, 0); k.smother = (s % 20) * 0.015
		for t in 90:
			var i := SimInput.new(); g.step(i); var past := g.bpos.x * k.side - Rink.GOAL_X
			if g.goals > 0: goals += 1; near_goal = minf(near_goal, past); break
			if k.hold > 0.0: held += 1; far_in = maxf(far_in, past); break
			if g.dead_t > 0.0: break
	var ok := goals > 20 and held > 20 and near_goal > r and far_in <= r + 0.001
	bad += int(not ok); print("%s  rolling in beside him: %d goals (whole ball over, at least %.0f mm past), %d grabbed in time (at most %.0f mm past; the ball is %.0f mm across)" % ["ok  " if ok else "FAIL", goals, (near_goal - r) * 1000, held, (far_in - r) * 1000, r * 2000])
	var saves := 0; var late := 0; var in_net := 0
	for s in 500:                                       # hard shots, saved close to the line
		var g := Sim.new(bal, s + 1); var k: Goalie = g.goalies[0]; g.runners[0].pos = Vector2(0, 8); k.pos = Vector2(26.65 * k.side, 0.0); var z := (s % 25 - 12) * 0.06; var v := 8.0 + s % 6 * 5.0
		g.bpos = Vector3(22.0 * k.side, 0.2 + s % 4 * 0.25, z); g.bvel = Vector3(v * k.side, 0.8, 0); g.shot_live = true; g.shot_react = 0.1
		for t in 60:
			g.step(SimInput.new())
			if g.events.any(func(e: Dictionary) -> bool: return e.type == "save"): saves += 1; late += int(g.bpos.x * k.side - Rink.GOAL_X > r and g.goals == 0); break
			if g.goals > 0: in_net += 1; break
	ok = saves > 50 and in_net > 10 and late == 0; bad += int(not ok)
	print("%s  shots: %d saved, %d in, %d called a save with the whole ball over the line" % ["ok  " if ok else "FAIL", saves, in_net, late])
	print("LINE GRAB: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
