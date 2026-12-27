extends SceneTree
## Does the goalie give the ball to their own team, and do they still have it a moment later? Whole computer games: ... -s tests/outlet.gd -- games=1 seed=1
func _init() -> void:
	var games := 1; var first := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("games="): games = int(a.substr(6))
		if a.begins_with("seed="): first = int(a.substr(5))
	var out := {"throws": 0, "after": 0, "lost": 0, "lost_soon": 0, "shot_soon": 0, "frozen": 0, "goals": 0}
	var bal := Sim.load_balance(); var teams := Teams.load_all(); var sk := Brain.load_skills()
	for s in range(first, first + games):
		var rules := Match.load_rules(); rules.half_minutes = 6
		var w := Match.create(bal, rules, teams[s % 8], teams[(s + 3) % 8], s); w.human_team = []; w.ctrl0 = -1
		var b := Brain.new(sk.medium, sk.medium, s)
		var from := -1; var t := 0; var had := false; var shots := [0, 0]
		for k in 60 * 60 * 14:
			if w.m.phase == Match.Ph.OVER: break
			var live: bool = w.m.phase == Match.Ph.PLAY
			w.step([], b.think(w))
			for e: Dictionary in w.events:
				if e.type == "goal": out.goals += 1
				if e.type == "frozen": out.frozen += 1
				if e.type == "goalie_throw" and not live: out.after += 1
				if e.type == "goalie_throw" and live:
					from = 0 if signf(w.bpos.x) == w.goalies[0].side and w.goalies[0].team == 0 or signf(w.bpos.x) == w.goalies[1].side and w.goalies[1].team == 0 else 1
					t = 0; had = false; out.throws += 1; shots = w.m.shots.duplicate()
			if from < 0: continue
			t += 1
			if w.dead_t > 0.0 or t > 360: from = -1; continue
			if w.m.shots[1 - from] > shots[1 - from]: out.shot_soon += 1; from = -1; continue
			if w.carrier >= 0 and not had:
				had = true
				if w.runners[w.carrier].team != from: out.lost += 1
			if w.carrier >= 0 and w.runners[w.carrier].team != from and t < 240 and t > 0 and t != 999 and not out.has("x%d_%d" % [s, out.throws]):
				out["x%d_%d" % [s, out.throws]] = 1; out.lost_soon += 1
	print("OUTLET throws in play %d  after the whistle %d  first to touch it: them %d  they have it within 4 s: %d  shot at us within 6 s: %d  frozen %d  goals %d" % [out.throws, out.after, out.lost, out.lost_soon, out.shot_soon, out.frozen, out.goals])
	quit()
