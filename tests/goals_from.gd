extends SceneTree
## Where the goals in whole computer games come from: how far out, what swing, a rebound or not, and what the goalie was doing.
## tests/h.sh goals_from.gd games=4 seed=1 [skill=medium] [number=value]      many at once: a loop over seed, then sort | uniq -c
func _init() -> void:
	var o := {"games": 1, "seed": 1, "skill": "medium", "first": "", "read": ""}; var bal := Sim.load_balance(); var rules := Match.load_rules()
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0); var v := a.get_slice("=", 1)
		if bal.has(k): bal[k] = float(v)
		elif o.has(k): o[k] = v
	rules.half_minutes = 9; rules.ot_can_tie = true; var teams := Teams.load_all(); var sk := Brain.load_skills()
	for k in ["first", "read"]: if o[k] != "": sk[o.skill].goalie_close[k] = float(o[k])
	for s in range(int(o.seed), int(o.seed) + int(o.games)):
		var w := Match.create(bal, rules, teams[s % 8], teams[(s * 3 + 1) % 8 if (s * 3 + 1) % 8 != s % 8 else (s + 1) % 8], s * 57 + 3); w.human_team = []; w.ctrl0 = -1
		w.m.ease = [float(sk[o.skill].goalie), float(sk[o.skill].goalie)]; w.m.close = [sk[o.skill].goalie_close, sk[o.skill].goalie_close]
		var b := Brain.new(sk[o.skill], sk[o.skill], s); var last := {}; var saved := -999; var keeper_st := -1; var keeper_off := 0.0; var keeper_out := 0.0
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 12:
			var kinds: Array[String] = []; for p: Runner in w.runners: kinds.append(p.swing_kind)
			for k in 2:
				if signf(w.goalies[k].side) == signf(w.bpos.x) and absf(w.bpos.x) > 24.0 and absf(w.bpos.x) < 26.0: keeper_st = w.goalies[k].st; keeper_off = absf(w.goalies[k].pos.y - w.bpos.z); keeper_out = Rink.GOAL_X - absf(w.goalies[k].pos.x)
			var sent := w.sent_by; var was := w.ball2(); var live := w.shot_live; var v := w.bvel
			w.step([], b.think(w))
			for e: Dictionary in w.events:
				if "tip" in str(e.type) or e.type in ["deflect", "body"]: last["tips"] = last.get("tips", 0) + 1
				if e.type == "save": saved = w.tick; last["saves"] = last.get("saves", 0) + 1
			if w.sent_by >= 0 and (w.sent_by != sent or w.shot_live and not live or w.bvel.distance_to(v) > 6.0 and kinds[w.sent_by] != "" and w.runners[w.sent_by].swing_kind != kinds[w.sent_by]):
				var g: Goalie = w.goalies[0] if signf(w.goalies[0].side) == signf(w.runners[w.sent_by].att) else w.goalies[1]
				last = {"kind": kinds[w.sent_by], "far": was.distance_to(Vector2(Rink.GOAL_X * g.side, 0)), "since": w.tick - saved, "st": g.st, "off": absf(g.pos.y - was.y * 0.3), "t": w.tick, "saves": 0, "react": w.shot_react, "v": w.bvel.length()}
			for e: Dictionary in w.events:
				if e.type == "goal":
					if last.is_empty(): print("GOAL none"); continue
					var f: float = last.far
					print("LONG %s %.0fm %.1fs later, %.0f m/s, last touch %s, goalie st %d, %.2f m off, %.1f m out, react %.2f, tips %d" % [last.kind, f, (w.tick - last.t) / 60.0, last.v, "same" if w.last_by == w.shot_by else "somebody else", keeper_st, keeper_off, keeper_out, last.react, last.get("tips", 0)] if f > 15.0 else "", "\nGOAL %s %s %s st%d saves%d age%d" % [last.kind if last.kind != "" else "none", "0-3" if f < 3.0 else "3-6" if f < 6.0 else "6-10" if f < 10.0 else "10-15" if f < 15.0 else "15+", "rebound" if last.since < 90 else "first", last.st, mini(last.saves, 1), mini((w.tick - last.t) / 30, 3)], "  EMPTY" if keeper_out > 4.0 or keeper_st < 0 else "  KEEPER")
	quit()
