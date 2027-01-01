extends SceneTree
## The goalie in practice is the one from the games: as many close shots go in, at every level (playtest, R48). tests/h.sh drill.gd
func _init() -> void:
	var bal := Sim.load_balance(); var sk := Brain.load_skills(); var bad := 0; var got := {}; var n := 260
	for lv: String in ["", "easy", "medium", "hard"]:
		var goals := 0; var react := 0.0
		for s in n:
			var g := Sim.new(bal, s * 31 + 7); g.drill = sk[lv] if lv != "" else {}; g.shots = s; var p: Runner = g.runners[0]
			p.pos = Vector2(Rink.GOAL_X - [4.0, 5.5, 7.0][s % 3], (s % 5 - 2) * 0.6); p.face = 0.0; g.bpos = Vector3(p.pos.x + 0.8, 0.073, p.pos.y + 0.3); p._gain(g, "broom"); var was := g.goals
			for k in 20: g.seen.append(g.bpos); g.seen_v.append(Vector3.ZERO)
			for k in 110:
				var i := SimInput.new(); i.side = 1.0; i.has_point = true; i.point = Vector3(Rink.GOAL_X, [0.2, 0.5, 1.0][s / 3 % 3], 0.75 if s % 2 else -0.75); i.wrist = k == 14; g.step(i)
				if k == 24: react += g.shot_react / n
				if g.goals > was: goals += 1; break
		got[lv] = goals * 100.0 / n; print("      %-7s %4.0f%% go in, sees a shot after %.2f s" % [lv if lv != "" else "none", got[lv], react])
	for x: Array in [["easy lets in more than medium", got.easy > got.medium], ["medium more than hard", got.medium > got.hard]]:
		bad += int(not x[1]); print("ok    " if x[1] else "FAIL  ", x[0])
	print("DRILL: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
