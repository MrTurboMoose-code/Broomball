extends SceneTree
## Lets the computer play itself with no picture and adds up what happened.
## godot --headless --path . -s tests/games.gd -- [games] [first seed] [home skill] [away skill]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var games := int(a[0]) if a.size() > 0 else 2
	var seed0 := int(a[1]) if a.size() > 1 else 1
	var bal := Sim.load_balance()
	for x in OS.get_environment("BAL").split(",", false): bal[x.get_slice("=", 0)] = float(x.get_slice("=", 1))      # BAL=goalie_hold=0.3,goalie_grab=0.4 tests/games.sh
	var rules := Match.load_rules()
	for x in OS.get_environment("RULES").split(",", false): rules[x.get_slice("=", 0)] = float(x.get_slice("=", 1))      # RULES=net_off_chance=1 tests/games.sh
	if OS.has_environment("PLACE"): rules.place = OS.get_environment("PLACE")          # PLACE=lake ICE=snowy tests/games.sh
	if OS.has_environment("ICE"): rules.rink = OS.get_environment("ICE")
	if OS.has_environment("CONTACT"): rules.contact = OS.get_environment("CONTACT")    # CONTACT=none KIND=women tests/games.sh
	var skills := Brain.load_skills()
	var teams := Teams.load_all().map(func(t: Dictionary) -> Dictionary: return Teams.of_kind(t, OS.get_environment("KIND")))
	var sum := {}
	var t0 := Time.get_ticks_usec()
	var ticks := 0
	var think := 0
	for g in games:
		var sd := seed0 + g
		var w := Match.create(bal, rules, teams[sd % 8], teams[(sd * 3 + 1) % 8 if (sd * 3 + 1) % 8 != sd % 8 else (sd + 1) % 8], sd * 7919)
		w.ctrl0 = -1
		w.human_team = []
		var br := Brain.new(skills[a[2] if a.size() > 2 else "medium"], skills[a[3] if a.size() > 3 else "medium"], sd)
		var ev := {}
		var has := [0, 0]
		var had := -1
		var pass_by := -1
		var third := [0, 0, 0]
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
			var t1 := Time.get_ticks_usec()
			var ai := br.think(w)
			think += Time.get_ticks_usec() - t1
			w.step([], ai)
			ticks += 1
			if w.carrier >= 0:
				var c: Runner = w.runners[w.carrier]
				if pass_by >= 0 and (c.idx != pass_by or c.swing_kind == ""):
					sum["passes"] = sum.get("passes", 0) + 1
					if c.team == w.runners[pass_by].team and c.idx != pass_by: sum["completed"] = sum.get("completed", 0) + 1
					elif c.team != w.runners[pass_by].team: sum["cut_off"] = sum.get("cut_off", 0) + 1
					pass_by = -1
				if c.team != had: sum["turnovers"] = sum.get("turnovers", 0) + 1; had = c.team
				var x := c.pos.x * c.att
				sum["carry_own" if x < 0.0 else ("carry_mid" if x < 12.0 else "carry_deep")] = sum.get("carry_own" if x < 0.0 else ("carry_mid" if x < 12.0 else "carry_deep"), 0) + 1.0 / 60.0
				if c.vel.length() < 1.0: sum["carry_still"] = sum.get("carry_still", 0) + 1.0 / 60.0
			elif w.m.live() and not w.held(): sum["loose"] = sum.get("loose", 0) + 1.0 / 60.0
			if w.m.live(): sum["live"] = sum.get("live", 0) + 1.0 / 60.0
			for p: Runner in w.runners:
				if p.swing_kind != "" and p.swing_t == p.swing_len - Sim.DT:
					sum["do_" + p.swing_kind] = sum.get("do_" + p.swing_kind, 0) + 1
					if p.swing_kind == "pass" and p.has_ball: pass_by = p.idx
			for e in w.events: ev[e.type] = ev.get(e.type, 0) + 1
			for e in w.events:      # out of play: hit from their own end or not, and straight or off something
				if e.type in ["out", "delay_out"] and w.last_by >= 0: var k0 := "out_" + ("own" if w.bpos.x * w.runners[w.last_by].att < -Rink.BLUE else "far") + ("" if w.sent_by >= 0 else "_off"); ev[k0] = ev.get(k0, 0) + 1
			if w.carrier >= 0: has[w.runners[w.carrier].team] += 1
			for p: Runner in w.runners:
				if not p.pos.is_finite() or (not p.out and p.over == 0.0 and Rink.edge(p.pos) > 0.05): print("BROKEN: player off the ice, seed ", sd, " tick ", w.tick, " ", p.pos); quit(1); return
			if not w.bpos.is_finite() or (w.dead_t <= 0.0 and w.m.phase == 1 and Rink.edge(w.ball2()) > 1.5 and w.bpos.y < 3.0): print("BROKEN: ball off the ice, seed ", sd, " tick ", w.tick, " ", w.bpos); quit(1); return
		print("%s %d - %d %s   shots %d-%d  ball %d%%-%d%%  half %d  %.1f min%s" % [w.m.teams[0].short, w.m.score[0], w.m.score[1], w.m.teams[1].short, w.m.shots[0], w.m.shots[1],
			has[0] * 100 / maxi(w.tick, 1), has[1] * 100 / maxi(w.tick, 1), w.m.half, w.tick / 3600.0, "" if w.m.phase == Match.Ph.OVER else "  NEVER ENDED: still going in half %d, phase %d, %d face-offs, %.0f s since the last" % [w.m.half, w.m.phase, w.m.draws, w.m.since_drop]])
		for k: String in ev: sum[k] = sum.get(k, 0) + ev[k]
		sum["home_goals"] = sum.get("home_goals", 0) + w.m.score[0]; sum["away_goals"] = sum.get("away_goals", 0) + w.m.score[1]
	var line := ""
	for k: String in ["home_goals", "away_goals", "offside", "delayed_offside", "icing", "icing_off", "out", "roof", "frozen", "hand_pass", "high_broom", "no_goal_crease", "no_goal_kick", "hit", "fall", "poked", "tripping", "interference", "from_behind", "boarding", "delay_out", "delay_ice", "delay_hold", "net_loose", "out_own", "out_own_off", "out_far", "out_far_off",
		"ball_broke", "hurt", "change", "sub", "boards_hit", "line_change", "draw_won", "strike", "kick", "save", "post", "blocked", "air_hit", "live", "loose", "carry_own", "carry_mid", "carry_deep", "carry_still", "slip", "stick", "nudge", "turnovers", "passes", "completed", "cut_off", "do_pass", "do_wrist", "do_half", "do_full", "do_golf", "do_flip", "do_kick", "hand", "jump", "dive", "knees", "lost", "tap"]:
		line += "%s %.1f   " % [k, sum.get(k, 0) / float(games)]
	print("PER GAME  ", line)
	print("TIME  %.3f ms a step in total, %.3f of it thinking" % [(Time.get_ticks_usec() - t0) / 1000.0 / ticks, think / 1000.0 / ticks])
	quit()
