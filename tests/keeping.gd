extends SceneTree
## What goalies do in whole computer games: how long they hold the ball, what they stop shots with, how often they come out, and what it costs.
## godot --headless --path . -s tests/keeping.gd -- games=1 seed=1 [skill=medium] [number=value ...]      Many at once: tests/keeping.sh
func _init() -> void:
	var o := {"games": 1, "seed": 1, "skill": "medium"}; var bal := Sim.load_balance(); var rules := Match.load_rules()
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0); var v := a.get_slice("=", 1)
		if bal.has(k): bal[k] = float(v)
		elif rules.has(k) and rules[k] is float: rules[k] = float(v)
		elif o.has(k): o[k] = v
	rules.half_minutes = 9; rules.ot_can_tie = true
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var s0 := int(o.seed)
	var n := {"games": 0, "goals": 0, "shots": 0, "saves": 0, "by_broom": 0, "by_leg": 0, "by_body": 0, "by_hand": 0, "holds": 0, "held_s": 0.0, "over_2.5s": 0, "threw": 0, "threw_lost": 0, "shot_after": 0, "frozen": 0, "frozen_alone": 0, "out": 0, "empty_goal": 0, "swats": 0, "sweeps": 0, "pokes": 0, "played": 0, "hurt": 0, "minutes": 0.0}
	var most := 0.0; var far := 0.0
	for s in range(s0, s0 + int(o.games)):
		var w := Match.create(bal, rules, teams[s % 8], teams[(s * 3 + 1) % 8 if (s * 3 + 1) % 8 != s % 8 else (s + 1) % 8], s * 57 + 3); w.human_team = []; w.ctrl0 = -1
		w.m.ease = [float(sk[o.skill].goalie), float(sk[o.skill].goalie)]; w.m.close = [sk[o.skill].goalie_close, sk[o.skill].goalie_close]
		var b := Brain.new(sk[o.skill], sk[o.skill], s); var t := [0.0, 0.0]; var away := [false, false]; var thrown := -1; var since := 0; var shots := [0, 0]; var got := false; var strayed := [9.0, 9.0]
		n.games += 1
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 12:
			w.step([], b.think(w))
			if w.m.phase == Match.Ph.PLAY: n.minutes += Sim.DT / 60.0
			for k in 2:
				var g: Goalie = w.goalies[k]
				if g.hold > 0.0 and w.m.phase == Match.Ph.PLAY: t[k] += Sim.DT
				elif t[k] > 0.0: n.holds += 1; n.held_s += t[k]; most = maxf(most, t[k]); n["over_2.5s"] += int(t[k] > 2.5); t[k] = 0.0
				var from := g.pos.distance_to(Vector2(Rink.GOAL_X * g.side, 0)) if g.off == Goalie.IN else 0.0
				if from > 2.6 and not away[k]: away[k] = true; n.out += 1
				elif from < 2.0: away[k] = false
				far = maxf(far, from); strayed[k] = 0.0 if from > 2.6 else strayed[k] + Sim.DT
			for e: Dictionary in w.events:
				match e.type:
					"goal":
						n.goals += 1
						for k in 2: if w.goalies[k].side == signf(w.bpos.x) and strayed[k] < 1.5: n.empty_goal += 1
					"hurt_seen": n.hurt += 1
					"swat": n.swats += 1
					"sweep": n.sweeps += 1
					"goalie_poke": n.pokes += 1
					"goalie_plays": n.played += 1
					"save":
						n.saves += 1; var what := str(w.get_meta("sb", ""))
						n["by_" + ({"broom": "broom", "blocker": "hand", "glove": "hand", "arm": "hand", "leg": "leg"}.get(what, "body") as String)] += 1
					"frozen":
						n.frozen += 1; var close := 99.0
						for g: Goalie in w.goalies:
							if g.hold > 0.0: for p: Runner in w.runners: if p.team != g.team and not p.out: close = minf(close, p.pos.distance_to(g.pos))
						n.frozen_alone += int(close > 6.0)
					"goalie_throw":
						if w.m.phase == Match.Ph.PLAY:
							n.threw += 1; thrown = 0 if w.goalies[0].pos.distance_to(w.ball2()) < w.goalies[1].pos.distance_to(w.ball2()) else 1; since = 0; got = false; shots = w.m.shots.duplicate()
			if thrown >= 0:
				since += 1
				if w.dead_t > 0.0 or since > 360: thrown = -1
				elif w.m.shots[1 - thrown] > shots[1 - thrown]: n.shot_after += 1; thrown = -1
				elif w.carrier >= 0 and not got: got = true; n.threw_lost += int(w.runners[w.carrier].team != thrown)
		n.shots += w.m.shots[0] + w.m.shots[1]
	var line := "KEEPING"
	for k: String in n: line += "  %s %.2f" % [k, n[k]]
	print(line, "  most %.2f  far %.2f" % [most, far]); quit()
